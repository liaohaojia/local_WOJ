param(
    [int]$Port = 8080
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent (Resolve-Path -LiteralPath $MyInvocation.MyCommand.Path)
$Root = Split-Path -Parent $ScriptRoot
$FrontendRoot = Join-Path $Root 'frontend'
$ProblemMarkdownPath = Join-Path $Root 'data\第二章23道算法题_OJ版.md'
$BuiltinCasesRoot = Join-Path $Root 'data\oj_data'
$ImportedPackagePath = Join-Path $Root 'data\imported_package.json'
$LibraryStorePath = Join-Path $Root 'data\library_store.json'
$ProblemAssetsRoot = Join-Path $Root 'data\problem_assets'
$Utf8 = [System.Text.Encoding]::UTF8
$script:LastHeartbeat = Get-Date
$script:ProblemsCache = $null
$script:LibraryStoreCache = $null

function Clean-Text {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    return (([string]$Text -replace '[``‘’]', '' -replace '\r\n?', "`n").Trim())
}

function Get-ContentType {
    param([string]$Path)
    switch ([System.IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        '.html' { 'text/html; charset=utf-8' }
        '.css' { 'text/css; charset=utf-8' }
        '.js' { 'application/javascript; charset=utf-8' }
        '.json' { 'application/json; charset=utf-8' }
        '.png' { 'image/png' }
        '.jpg' { 'image/jpeg' }
        '.jpeg' { 'image/jpeg' }
        '.gif' { 'image/gif' }
        '.webp' { 'image/webp' }
        '.svg' { 'image/svg+xml' }
        default { 'text/plain; charset=utf-8' }
    }
}

function Write-HttpResponse {
    param([System.IO.Stream]$Stream,[int]$StatusCode,[string]$ContentType,[byte[]]$Body)
    $statusText = switch ($StatusCode) { 200 {'OK'} 404 {'Not Found'} 500 {'Internal Server Error'} default {'OK'} }
    $headers = @(
        "HTTP/1.1 $StatusCode $statusText"
        "Content-Type: $ContentType"
        "Content-Length: $($Body.Length)"
        'Connection: close'
        'Cache-Control: no-store, no-cache, must-revalidate, max-age=0'
        'Pragma: no-cache'
        'Expires: 0'
        ''
        ''
    ) -join "`r`n"
    $headerBytes = $Utf8.GetBytes($headers)
    $Stream.Write($headerBytes,0,$headerBytes.Length)
    if ($Body.Length -gt 0) { $Stream.Write($Body,0,$Body.Length) }
}

function Write-JsonResponse {
    param([System.IO.Stream]$Stream,[object]$Payload,[int]$StatusCode = 200)
    $json = $Payload | ConvertTo-Json -Depth 12
    Write-HttpResponse -Stream $Stream -StatusCode $StatusCode -ContentType 'application/json; charset=utf-8' -Body ($Utf8.GetBytes($json))
}

function Write-JsonArrayResponse {
    param([System.IO.Stream]$Stream,[object[]]$Items,[int]$StatusCode = 200)
    $array = @($Items)
    if ($array.Count -eq 0) {
        $json = '[]'
    }
    elseif ($array.Count -eq 1) {
        $json = '[' + (($array[0] | ConvertTo-Json -Depth 12 -Compress)) + ']'
    }
    else {
        $json = $array | ConvertTo-Json -Depth 12
    }
    Write-HttpResponse -Stream $Stream -StatusCode $StatusCode -ContentType 'application/json; charset=utf-8' -Body ($Utf8.GetBytes($json))
}

function Write-Utf8NoBomFile {
    param([string]$Path,[string]$Content)
    $encoding = New-Object System.Text.UTF8Encoding($false)
    $normalized = ([string]$Content).Replace([string][char]0xFEFF, '')
    [System.IO.File]::WriteAllText($Path, $normalized, $encoding)
}

function Invoke-ProcessText {
    param([string]$FilePath,[string]$Arguments,[string]$StandardInput = '',[int]$TimeoutMs = 2000)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FilePath
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    $null = $process.Start()
    if ($null -ne $StandardInput) { $process.StandardInput.Write($StandardInput) }
    $process.StandardInput.Close()
    if (-not $process.WaitForExit($TimeoutMs)) {
        try { $process.Kill() } catch {}
        return [pscustomobject]@{ TimedOut = $true; ExitCode = $null; StdOut = ''; StdErr = 'timeout' }
    }
    return [pscustomobject]@{ TimedOut = $false; ExitCode = $process.ExitCode; StdOut = $process.StandardOutput.ReadToEnd(); StdErr = $process.StandardError.ReadToEnd() }
}

function Get-Section {
    param([string]$Body,[string[]]$Labels)
    foreach ($label in $Labels) {
        $pattern = "【$([regex]::Escape($label))】\s*(.*?)(?=\r?\n【|$)"
        $match = [regex]::Match($Body,$pattern,[Text.RegularExpressions.RegexOptions]::Singleline)
        if ($match.Success) { return (Clean-Text $match.Groups[1].Value) }
    }
    return ''
}

function Get-RestrictionsFromText {
    param([string]$Text,[string]$Title)
    $restrictions = New-Object System.Collections.Generic.List[string]
    $body = [string]$Text
    if ($body -match 'STL|标准模板库') { $restrictions.Add('禁止使用 STL/标准模板库') }
    if ($body -match '递归') { $restrictions.Add('注意递归/非递归要求') }
    if ($body -match '时间限制') {
        $v = Get-Section -Body $body -Labels @('时间限制')
        if ($v) { $restrictions.Add('时间限制: ' + $v) }
    }
    if ($body -match '内存限制') {
        $v = Get-Section -Body $body -Labels @('内存限制')
        if ($v) { $restrictions.Add('内存限制: ' + $v) }
    }
    if ($Title -match '链表') { $restrictions.Add('应按链表思路实现，避免直接用 STL 容器替代') }
    if ($Title -match '顺序表') { $restrictions.Add('应按顺序表/数组思路实现') }
    if ($Title -match '集合') { $restrictions.Add('注意集合语义与去重规则') }
    return @($restrictions)
}

function Get-DataHints {
    param([string]$Body,[string]$Title)
    $items = New-Object System.Collections.Generic.List[string]
    $text = [string]$Body
    $matches = [regex]::Matches($text,'[NnMmKk]\s*[、,，]?[NnMmKk]??<=?\s*\d+')
    foreach ($m in $matches) { if ($m.Value) { $items.Add($m.Value) } }
    if ($text -match 'int 范围|整数在int范围') { $items.Add('整数在 int 范围内') }
    if ($Title -match '集合') { $items.Add('集合内部元素默认不重复') }
    if ($Title -match '递增') { $items.Add('输入默认按严格递增顺序给出') }
    if ($Title -match '链表') { $items.Add('输出只检查链表遍历结果') }
    if ($Title -match '双链表') { $items.Add('需关注前驱/后继指针关系') }
    if ($Title -match '第 k|第k|第 k 小|第k小') { $items.Add('k 满足 1 <= k <= 元素总数') }
    if ($items.Count -eq 0) {
        $items.Add('请结合题面理解输入规模与数据约定')
    }
    return @($items | Select-Object -Unique)
}

function Get-Tags {
    param([string]$Title,[string]$Body)
    $tags = New-Object System.Collections.Generic.List[string]
    $text = $Title + ' ' + $Body
    if ($text -match '顺序表|数组') { $tags.Add('顺序表') }
    if ($text -match '单链表') { $tags.Add('单链表') }
    if ($text -match '双链表') { $tags.Add('双链表') }
    if ($text -match '循环') { $tags.Add('循环链表') }
    if ($text -match '并集|交集|差集') { $tags.Add('集合运算') }
    if ($text -match '递增|递减|有序|归并') { $tags.Add('有序表') }
    if ($text -match '第k|第 k|第 k 小|第k小') { $tags.Add('查找') }
    if ($text -match '删除') { $tags.Add('删除') }
    if ($text -match '插入') { $tags.Add('插入') }
    if ($text -match '负数') { $tags.Add('稳定重排') }
    if ($tags.Count -eq 0) { $tags.Add('数据结构') }
    return @($tags | Select-Object -Unique)
}

function Load-BuiltinCases {
    param([int]$Id)
    $dir = Join-Path $BuiltinCasesRoot ('problem_{0:d2}' -f $Id)
    if (-not (Test-Path $dir)) { return @() }
    $manifest = Get-Content (Join-Path $dir 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    return @(
        foreach ($case in @($manifest.cases)) {
            [pscustomobject]@{
                name        = $case.name
                description = $case.description
                points      = [int]$case.points
                input       = Get-Content (Join-Path $dir $case.input_file) -Raw -Encoding UTF8
                expected    = Get-Content (Join-Path $dir $case.output_file) -Raw -Encoding UTF8
            }
        }
    )
}

function Parse-BuiltinProblems {
    $raw = Get-Content -LiteralPath $ProblemMarkdownPath -Raw -Encoding UTF8
    $blocks = [regex]::Matches($raw,'(?ms)^##\s+(\d+)\.\s+(.+?)\r?\n(.*?)(?=^##\s+\d+\.|\z)')
    $items = @()
    foreach ($block in $blocks) {
        $id = [int]$block.Groups[1].Value
        $title = Clean-Text $block.Groups[2].Value
        $body = $block.Groups[3].Value.Trim()
        $cases = @(Load-BuiltinCases -Id $id)
        $samples = @(
            $cases | Select-Object -First 2 | ForEach-Object {
                [pscustomobject]@{
                    title = $_.description
                    input = Clean-Text $_.input
                    output = Clean-Text $_.expected
                    description = $_.description
                }
            }
        )
        $items += [pscustomobject]@{
            id = $id
            code = ('P{0:d4}' -f $id)
            title = $title
            score = @($cases).Count
            full_score = @($cases).Count
            source = 'builtin'
            timeLimit = (Get-Section -Body $body -Labels @('时间限制'))
            memoryLimit = (Get-Section -Body $body -Labels @('内存限制'))
            description = Get-Section -Body $body -Labels @('问题描述','题目描述')
            inputFormat = Get-Section -Body $body -Labels @('输入格式')
            outputFormat = Get-Section -Body $body -Labels @('输出格式')
            notes = Get-Section -Body $body -Labels @('说明','样例说明','备注')
            samples = $samples
            cases = $cases
            tags = Get-Tags -Title $title -Body $body
            dataHints = Get-DataHints -Body $body -Title $title
            restrictions = Get-RestrictionsFromText -Text $body -Title $title
            supportedLanguages = @('c','cpp','java','python')
        }
    }
    return @($items)
}

function Load-ImportedPackage {
    if (-not (Test-Path -LiteralPath $ImportedPackagePath)) { return $null }
    $raw = Get-Content -LiteralPath $ImportedPackagePath -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
    $data = $raw | ConvertFrom-Json
    return @(
        foreach ($problem in @($data.problems)) {
            Add-Member -InputObject $problem -NotePropertyName source -NotePropertyValue 'imported' -Force
            if (-not ($problem.PSObject.Properties.Name -contains 'tags')) { Add-Member -InputObject $problem -NotePropertyName tags -NotePropertyValue @('导入题库') -Force }
            if (-not ($problem.PSObject.Properties.Name -contains 'dataHints')) { Add-Member -InputObject $problem -NotePropertyName dataHints -NotePropertyValue @('请以导入题库中的约定为准') -Force }
            if (-not ($problem.PSObject.Properties.Name -contains 'restrictions')) { Add-Member -InputObject $problem -NotePropertyName restrictions -NotePropertyValue @() -Force }
            if (-not ($problem.PSObject.Properties.Name -contains 'supportedLanguages')) { Add-Member -InputObject $problem -NotePropertyName supportedLanguages -NotePropertyValue @('c','cpp','java','python') -Force }
            if (-not ($problem.PSObject.Properties.Name -contains 'samples') -or @($problem.samples).Count -lt 2) {
                $problem.samples = @($problem.cases | Select-Object -First 2 | ForEach-Object { [pscustomobject]@{ title = $_.description; input = Clean-Text $_.input; output = Clean-Text $_.expected; description = $_.description } })
            }
            $problem
        }
    )
}

function New-LibraryFolder {
    param([string]$Name,[string]$Kind = 'custom')
    return [pscustomobject]@{
        folderId = ([Guid]::NewGuid().ToString('N'))
        name = [string]$Name
        kind = [string]$Kind
        isProtected = ($Kind -eq 'builtin')
        createdAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    }
}

function Convert-ToLibraryProblem {
    param([pscustomobject]$Problem,[string]$FolderId,[string]$SourceType,[string]$SourceName,[string]$LibraryProblemId = '')
    $problemId = if ([string]::IsNullOrWhiteSpace($LibraryProblemId)) { ([Guid]::NewGuid().ToString('N')) } else { $LibraryProblemId }
    $draftWarnings = if ($Problem.PSObject.Properties.Name -contains 'draftWarnings') { @([string[]]@($Problem.draftWarnings)) } else { @() }
    $statementImages = if ($Problem.PSObject.Properties.Name -contains 'statementImages') { @($Problem.statementImages) } else { @() }
    $originLibraryProblemId = if ($Problem.PSObject.Properties.Name -contains 'originLibraryProblemId' -and -not [string]::IsNullOrWhiteSpace([string]$Problem.originLibraryProblemId)) { [string]$Problem.originLibraryProblemId } else { $problemId }
    $hiddenInBuiltin = if ($Problem.PSObject.Properties.Name -contains 'hiddenInBuiltin') { [bool]$Problem.hiddenInBuiltin } else { $false }
    return [pscustomobject]@{
        libraryProblemId = $problemId
        originLibraryProblemId = $originLibraryProblemId
        folderId = [string]$FolderId
        sourceType = [string]$SourceType
        sourceName = [string]$SourceName
        hiddenInBuiltin = $hiddenInBuiltin
        code = [string]$Problem.code
        title = [string]$Problem.title
        timeLimit = [string]$Problem.timeLimit
        memoryLimit = [string]$Problem.memoryLimit
        description = [string]$Problem.description
        inputFormat = [string]$Problem.inputFormat
        outputFormat = [string]$Problem.outputFormat
        notes = [string]$Problem.notes
        tags = @([string[]]@($Problem.tags))
        dataHints = @([string[]]@($Problem.dataHints))
        restrictions = @([string[]]@($Problem.restrictions))
        supportedLanguages = @([string[]]@($Problem.supportedLanguages))
        statementImages = @(
            foreach ($image in @($statementImages)) {
                [pscustomobject]@{
                    src = [string]$image.src
                    alt = [string]$image.alt
                    caption = [string]$image.caption
                }
            }
        )
        samples = @(
            foreach ($sample in @($Problem.samples)) {
                [pscustomobject]@{
                    title = [string]$sample.title
                    description = [string]$sample.description
                    input = [string]$sample.input
                    output = [string]$sample.output
                }
            }
        )
        cases = @(
            foreach ($case in @($Problem.cases)) {
                [pscustomobject]@{
                    name = [string]$case.name
                    description = [string]$case.description
                    points = [int]$case.points
                    input = [string]$case.input
                    expected = [string]$case.expected
                }
            }
        )
        draftWarnings = $draftWarnings
        createdAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    }
}

function Convert-ToRuntimeProblem {
    param([pscustomobject]$LibraryProblem,[int]$Id)
    $draftWarnings = if ($LibraryProblem.PSObject.Properties.Name -contains 'draftWarnings') { @([string[]]@($LibraryProblem.draftWarnings)) } else { @() }
    $tags = if ($LibraryProblem.PSObject.Properties.Name -contains 'tags') { @([string[]]@($LibraryProblem.tags)) } else { @() }
    $dataHints = if ($LibraryProblem.PSObject.Properties.Name -contains 'dataHints') { @([string[]]@($LibraryProblem.dataHints)) } else { @() }
    $restrictions = if ($LibraryProblem.PSObject.Properties.Name -contains 'restrictions') { @([string[]]@($LibraryProblem.restrictions)) } else { @() }
    $supportedLanguages = if ($LibraryProblem.PSObject.Properties.Name -contains 'supportedLanguages') { @([string[]]@($LibraryProblem.supportedLanguages)) } else { @('c','cpp','java','python') }
    $samples = if ($LibraryProblem.PSObject.Properties.Name -contains 'samples') { @($LibraryProblem.samples) } else { @() }
    $cases = if ($LibraryProblem.PSObject.Properties.Name -contains 'cases') { @($LibraryProblem.cases) } else { @() }
    $statementImages = if ($LibraryProblem.PSObject.Properties.Name -contains 'statementImages') { @($LibraryProblem.statementImages) } else { @() }
    return [pscustomobject]@{
        id = $Id
        libraryProblemId = [string]$LibraryProblem.libraryProblemId
        folderId = [string]$LibraryProblem.folderId
        code = [string]$LibraryProblem.code
        title = [string]$LibraryProblem.title
        score = @($cases).Count
        full_score = @($cases).Count
        source = [string]$LibraryProblem.sourceType
        sourceName = [string]$LibraryProblem.sourceName
        timeLimit = [string]$LibraryProblem.timeLimit
        memoryLimit = [string]$LibraryProblem.memoryLimit
        description = [string]$LibraryProblem.description
        inputFormat = [string]$LibraryProblem.inputFormat
        outputFormat = [string]$LibraryProblem.outputFormat
        notes = [string]$LibraryProblem.notes
        tags = $tags
        dataHints = $dataHints
        restrictions = $restrictions
        supportedLanguages = $supportedLanguages
        samples = $samples
        statementImages = @(foreach ($image in @($statementImages)) { [pscustomobject]@{ src = [string]$image.src; alt = [string]$image.alt; caption = [string]$image.caption } })
        cases = $cases
        draftWarnings = $draftWarnings
    }
}

function Build-LibraryStore {
    $builtinFolder = New-LibraryFolder -Name '总题库' -Kind 'builtin'
    $builtinProblems = @(
        foreach ($problem in Parse-BuiltinProblems) {
            Convert-ToLibraryProblem -Problem $problem -FolderId $builtinFolder.folderId -SourceType 'builtin' -SourceName $builtinFolder.name
        }
    )

    $folders = @($builtinFolder)
    $problems = @($builtinProblems)
    $selectedProblemIds = @($builtinProblems | ForEach-Object { $_.libraryProblemId })

    $imported = Load-ImportedPackage
    if ($imported -and @($imported).Count -gt 0) {
        $importFolder = New-LibraryFolder -Name '历史导入题库' -Kind 'imported'
        $folders += $importFolder
        $importProblems = @(
            foreach ($problem in @($imported)) {
                Convert-ToLibraryProblem -Problem $problem -FolderId $importFolder.folderId -SourceType 'imported' -SourceName $importFolder.name
            }
        )
        $problems += $importProblems
        $selectedProblemIds = @($importProblems | ForEach-Object { $_.libraryProblemId })
    }

    return [pscustomobject]@{
        version = 1
        folders = @($folders)
        problems = @($problems)
        selectedProblemIds = @([string[]]@($selectedProblemIds))
    }
}

function Save-LibraryStore {
    param([pscustomobject]$Store)
    $Store | ConvertTo-Json -Depth 16 | Set-Content -LiteralPath $LibraryStorePath -Encoding UTF8 -NoNewline
    $script:LibraryStoreCache = $Store
    $script:ProblemsCache = $null
}

function Normalize-LibraryStore {
    param([pscustomobject]$Store)
    foreach ($folder in @($Store.folders)) {
        if (-not ($folder.PSObject.Properties.Name -contains 'isProtected')) { Add-Member -InputObject $folder -NotePropertyName isProtected -NotePropertyValue ([string]$folder.kind -eq 'builtin') -Force }
    }
    foreach ($problem in @($Store.problems)) {
        if (-not ($problem.PSObject.Properties.Name -contains 'draftWarnings')) { Add-Member -InputObject $problem -NotePropertyName draftWarnings -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'tags')) { Add-Member -InputObject $problem -NotePropertyName tags -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'dataHints')) { Add-Member -InputObject $problem -NotePropertyName dataHints -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'restrictions')) { Add-Member -InputObject $problem -NotePropertyName restrictions -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'supportedLanguages')) { Add-Member -InputObject $problem -NotePropertyName supportedLanguages -NotePropertyValue @('c','cpp','java','python') -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'samples')) { Add-Member -InputObject $problem -NotePropertyName samples -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'statementImages')) { Add-Member -InputObject $problem -NotePropertyName statementImages -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'cases')) { Add-Member -InputObject $problem -NotePropertyName cases -NotePropertyValue @() -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'originLibraryProblemId')) { Add-Member -InputObject $problem -NotePropertyName originLibraryProblemId -NotePropertyValue ([string]$problem.libraryProblemId) -Force }
        if (-not ($problem.PSObject.Properties.Name -contains 'hiddenInBuiltin')) { Add-Member -InputObject $problem -NotePropertyName hiddenInBuiltin -NotePropertyValue $false -Force }
    }
    if (-not ($Store.PSObject.Properties.Name -contains 'selectedProblemIds')) { Add-Member -InputObject $Store -NotePropertyName selectedProblemIds -NotePropertyValue @() -Force }
    return $Store
}

function Get-LibraryStore {
    if ($null -ne $script:LibraryStoreCache) { return $script:LibraryStoreCache }
    if (-not (Test-Path -LiteralPath $LibraryStorePath)) {
        $store = Build-LibraryStore
        Save-LibraryStore -Store $store
        return $store
    }
    $raw = Get-Content -LiteralPath $LibraryStorePath -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($raw)) {
        $store = Build-LibraryStore
        Save-LibraryStore -Store $store
        return $store
    }
    $script:LibraryStoreCache = Normalize-LibraryStore -Store ($raw | ConvertFrom-Json)
    Save-LibraryStore -Store $script:LibraryStoreCache
    return $script:LibraryStoreCache
}

function Get-LibraryState {
    $store = Get-LibraryStore
    $selected = @([string[]]@($store.selectedProblemIds))
    return [pscustomobject]@{
        folders = @(
            foreach ($folder in @($store.folders)) {
                $folderProblems = if ([bool]$folder.isProtected) {
                    @($store.problems | Where-Object { -not [bool]$_.hiddenInBuiltin })
                }
                else {
                    @($store.problems | Where-Object { [string]$_.folderId -eq [string]$folder.folderId })
                }
                $selectedCount = @($folderProblems | Where-Object { $selected -contains [string]$_.libraryProblemId }).Count
                [pscustomobject]@{
                    folderId = [string]$folder.folderId
                    name = [string]$folder.name
                    kind = [string]$folder.kind
                    isProtected = [bool]$folder.isProtected
                    problemCount = @($folderProblems).Count
                    selectedCount = $selectedCount
                }
            }
        )
        problems = @(
            foreach ($problem in @($store.problems)) {
                [pscustomobject]@{
                    libraryProblemId = [string]$problem.libraryProblemId
                    originLibraryProblemId = [string]$problem.originLibraryProblemId
                    folderId = [string]$problem.folderId
                    sourceType = [string]$problem.sourceType
                    sourceName = [string]$problem.sourceName
                    folderProtected = [bool](($store.folders | Where-Object { [string]$_.folderId -eq [string]$problem.folderId } | Select-Object -First 1).isProtected)
                    hiddenInBuiltin = [bool]$problem.hiddenInBuiltin
                    canMove = (@('builtin','book_adapted') -notcontains [string]$problem.sourceType)
                    code = [string]$problem.code
                    title = [string]$problem.title
                    tags = @([string[]]@($problem.tags))
                    hasDraftWarnings = @($problem.draftWarnings).Count -gt 0
                    selected = $selected -contains [string]$problem.libraryProblemId
                }
            }
        )
        selectedProblemIds = $selected
    }
}

function Set-LibrarySelection {
    param([string[]]$SelectedProblemIds)
    $store = Get-LibraryStore
    $validIds = @($store.problems | ForEach-Object { [string]$_.libraryProblemId })
    $store.selectedProblemIds = @(
        foreach ($id in @($SelectedProblemIds)) {
            $stringId = [string]$id
            if ($validIds -contains $stringId) { $stringId }
        }
    )
    Save-LibraryStore -Store $store
    return $store
}

function Add-LibraryProblems {
    param([string]$FolderName,[string]$FolderKind,[string]$SourceType,[string]$SourceName,[object[]]$Problems,[switch]$SelectAdded,[string]$FolderId = '')
    $store = Get-LibraryStore
    $folder = $null
    if (-not [string]::IsNullOrWhiteSpace($FolderId)) {
        $folder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$FolderId } | Select-Object -First 1)
    }
    if ($null -eq $folder) {
        $folder = New-LibraryFolder -Name $FolderName -Kind $FolderKind
        $store.folders += $folder
    }
    $added = @(
        foreach ($problem in @($Problems)) {
            Convert-ToLibraryProblem -Problem $problem -FolderId $folder.folderId -SourceType $SourceType -SourceName $SourceName
        }
    )
    $store.problems += $added
    if ($SelectAdded) {
        $store.selectedProblemIds = @([string[]]@($store.selectedProblemIds + ($added | ForEach-Object { $_.libraryProblemId })))
    }
    Save-LibraryStore -Store $store
    return [pscustomobject]@{
        folder = $folder
        problems = $added
    }
}

function Get-PayloadString {
    param([object]$Payload,[string]$Name,[string]$DefaultValue = '')
    if ($null -eq $Payload) { return $DefaultValue }
    if (-not ($Payload.PSObject.Properties.Name -contains $Name)) { return $DefaultValue }
    return [string]$Payload.$Name
}

function Add-LibraryFolder {
    param([string]$FolderName,[string]$FolderKind = 'custom')
    $store = Get-LibraryStore
    $name = [string]$FolderName
    if ([string]::IsNullOrWhiteSpace($name)) { throw '文件夹名称不能为空。' }
    $existing = ($store.folders | Where-Object { [string]$_.name -eq $name } | Select-Object -First 1)
    if ($null -ne $existing) { return $existing }
    $folder = New-LibraryFolder -Name $name -Kind $FolderKind
    $store.folders += $folder
    Save-LibraryStore -Store $store
    return $folder
}

function Rename-LibraryFolder {
    param([string]$FolderId,[string]$FolderName)
    $store = Get-LibraryStore
    $folder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$FolderId } | Select-Object -First 1)
    if ($null -eq $folder) { throw '文件夹不存在。' }
    $name = [string]$FolderName
    if ([string]::IsNullOrWhiteSpace($name)) { throw '文件夹名称不能为空。' }
    $existing = ($store.folders | Where-Object { [string]$_.folderId -ne [string]$FolderId -and [string]$_.name -eq $name } | Select-Object -First 1)
    if ($null -ne $existing) { throw '文件夹名称已存在。' }
    $oldName = [string]$folder.name
    $folder.name = $name
    foreach ($problem in @($store.problems | Where-Object { [string]$_.folderId -eq [string]$FolderId })) {
        if ([string]$problem.sourceName -eq $oldName) {
            $problem.sourceName = $name
        }
    }
    Save-LibraryStore -Store $store
    return $folder
}

function Remove-LibraryFolder {
    param([string]$FolderId)
    $store = Get-LibraryStore
    $folder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$FolderId } | Select-Object -First 1)
    if ($null -eq $folder) { throw '文件夹不存在。' }
    if ([bool]$folder.isProtected) { throw '总题库文件夹不允许删除。' }
    $problemIds = @($store.problems | Where-Object { [string]$_.folderId -eq [string]$FolderId } | ForEach-Object { [string]$_.libraryProblemId })
    $store.folders = @($store.folders | Where-Object { [string]$_.folderId -ne [string]$FolderId })
    $store.problems = @($store.problems | Where-Object { [string]$_.folderId -ne [string]$FolderId })
    $store.selectedProblemIds = @([string[]]@($store.selectedProblemIds | Where-Object { $problemIds -notcontains [string]$_ }))
    Save-LibraryStore -Store $store
    return [pscustomobject]@{ removedProblemCount = @($problemIds).Count }
}

function Remove-LibraryProblem {
    param([string]$LibraryProblemId)
    $store = Get-LibraryStore
    $problem = ($store.problems | Where-Object { [string]$_.libraryProblemId -eq [string]$LibraryProblemId } | Select-Object -First 1)
    if ($null -eq $problem) { throw '题目不存在。' }
    $store.problems = @($store.problems | Where-Object { [string]$_.libraryProblemId -ne [string]$LibraryProblemId })
    $store.selectedProblemIds = @([string[]]@($store.selectedProblemIds | Where-Object { [string]$_ -ne [string]$LibraryProblemId }))
    Save-LibraryStore -Store $store
    return $problem
}

function Rename-LibraryProblem {
    param([string]$LibraryProblemId,[string]$Title)
    $store = Get-LibraryStore
    $problem = ($store.problems | Where-Object { [string]$_.libraryProblemId -eq [string]$LibraryProblemId } | Select-Object -First 1)
    if ($null -eq $problem) { throw '题目不存在。' }
    $name = [string]$Title
    if ([string]::IsNullOrWhiteSpace($name)) { throw '题目名称不能为空。' }
    $problem.title = $name
    Save-LibraryStore -Store $store
    return $problem
}

function Copy-LibraryProblem {
    param([string]$LibraryProblemId,[string]$TargetFolderId)
    $store = Get-LibraryStore
    $problem = ($store.problems | Where-Object { [string]$_.libraryProblemId -eq [string]$LibraryProblemId } | Select-Object -First 1)
    if ($null -eq $problem) { throw '题目不存在。' }
    $targetFolder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$TargetFolderId } | Select-Object -First 1)
    if ($null -eq $targetFolder) { throw '目标文件夹不存在。' }
    if ([bool]$targetFolder.isProtected) { throw '不允许复制到总题库。' }
    $originId = if ($problem.PSObject.Properties.Name -contains 'originLibraryProblemId' -and -not [string]::IsNullOrWhiteSpace([string]$problem.originLibraryProblemId)) { [string]$problem.originLibraryProblemId } else { [string]$problem.libraryProblemId }
    $existing = ($store.problems | Where-Object { [string]$_.folderId -eq [string]$TargetFolderId -and [string]$_.originLibraryProblemId -eq $originId } | Select-Object -First 1)
    if ($null -ne $existing) { return $existing }
    $copySource = [pscustomobject]@{
        originLibraryProblemId = $originId
        hiddenInBuiltin = $true
        code = [string]$problem.code
        title = [string]$problem.title
        timeLimit = [string]$problem.timeLimit
        memoryLimit = [string]$problem.memoryLimit
        description = [string]$problem.description
        inputFormat = [string]$problem.inputFormat
        outputFormat = [string]$problem.outputFormat
        notes = [string]$problem.notes
        tags = @([string[]]@($problem.tags))
        dataHints = @([string[]]@($problem.dataHints))
        restrictions = @([string[]]@($problem.restrictions))
        supportedLanguages = @([string[]]@($problem.supportedLanguages))
        statementImages = @($problem.statementImages)
        samples = @($problem.samples)
        cases = @($problem.cases)
        draftWarnings = @($problem.draftWarnings)
    }
    $copy = Convert-ToLibraryProblem -Problem $copySource -FolderId $targetFolder.folderId -SourceType ([string]$problem.sourceType) -SourceName ([string]$problem.sourceName)
    $store.problems += $copy
    Save-LibraryStore -Store $store
    return $copy
}

function Move-LibraryProblem {
    param([string]$LibraryProblemId,[string]$TargetFolderId)
    $store = Get-LibraryStore
    $problem = ($store.problems | Where-Object { [string]$_.libraryProblemId -eq [string]$LibraryProblemId } | Select-Object -First 1)
    if ($null -eq $problem) { throw '题目不存在。' }
    $sourceFolder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$problem.folderId } | Select-Object -First 1)
    if ($null -ne $sourceFolder -and [bool]$sourceFolder.isProtected) { throw '总题库中的题目不允许移动。' }
    if (@('builtin','book_adapted') -contains [string]$problem.sourceType) { throw '该题目和第二章一样不允许移动。' }
    $targetFolder = ($store.folders | Where-Object { [string]$_.folderId -eq [string]$TargetFolderId } | Select-Object -First 1)
    if ($null -eq $targetFolder) { throw '目标文件夹不存在。' }
    if ([bool]$targetFolder.isProtected) { throw '不允许移动到总题库。' }

    $problem.folderId = [string]$targetFolder.folderId
    Save-LibraryStore -Store $store
    return $problem
}

function Convert-PackageProblemToRuntimeProblem {
    param([pscustomobject]$Problem)
    if (-not ($Problem.PSObject.Properties.Name -contains 'tags')) { Add-Member -InputObject $Problem -NotePropertyName tags -NotePropertyValue @('导入题库') -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'dataHints')) { Add-Member -InputObject $Problem -NotePropertyName dataHints -NotePropertyValue @('请以导入题库中的约定为准') -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'restrictions')) { Add-Member -InputObject $Problem -NotePropertyName restrictions -NotePropertyValue @() -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'supportedLanguages')) { Add-Member -InputObject $Problem -NotePropertyName supportedLanguages -NotePropertyValue @('c','cpp','java','python') -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'draftWarnings')) { Add-Member -InputObject $Problem -NotePropertyName draftWarnings -NotePropertyValue @() -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'statementImages')) { Add-Member -InputObject $Problem -NotePropertyName statementImages -NotePropertyValue @() -Force }
    if (-not ($Problem.PSObject.Properties.Name -contains 'samples') -or @($Problem.samples).Count -lt 2) {
        $Problem.samples = @($Problem.cases | Select-Object -First 2 | ForEach-Object { [pscustomobject]@{ title = $_.description; input = Clean-Text $_.input; output = Clean-Text $_.expected; description = $_.description } })
    }
    return $Problem
}

function Read-PackageProblemsFromDirectory {
    param([string]$PackageDir)
    $manifestPath = Join-Path $PackageDir 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath)) { throw "题库目录缺少 manifest.json: $PackageDir" }
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $problems = @()
    foreach ($meta in @($manifest.problems)) {
        $problemDir = Join-Path $PackageDir ('problem_{0:d2}' -f [int]$meta.id)
        $problemJsonPath = Join-Path $problemDir 'problem.json'
        $statement = if (Test-Path -LiteralPath $problemJsonPath) { Get-Content -LiteralPath $problemJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { [pscustomobject]@{} }
        $cases = @(
            foreach ($caseMeta in @($meta.cases)) {
                [pscustomobject]@{
                    name = [string]$caseMeta.name
                    description = [string]$caseMeta.description
                    points = [int]$caseMeta.points
                    input = Get-Content -LiteralPath (Join-Path $problemDir $caseMeta.input_file) -Raw -Encoding UTF8
                    expected = Get-Content -LiteralPath (Join-Path $problemDir $caseMeta.output_file) -Raw -Encoding UTF8
                }
            }
        )
        $problem = [pscustomobject]@{
            id = [int]$meta.id
            code = if ($statement.PSObject.Properties.Name -contains 'code') { [string]$statement.code } else { ('P{0:d4}' -f [int]$meta.id) }
            title = if ($statement.PSObject.Properties.Name -contains 'title') { [string]$statement.title } else { [string]$meta.title }
            score = @($cases).Count
            full_score = @($cases).Count
            timeLimit = if ($statement.PSObject.Properties.Name -contains 'timeLimit') { [string]$statement.timeLimit } else { '1000ms' }
            memoryLimit = if ($statement.PSObject.Properties.Name -contains 'memoryLimit') { [string]$statement.memoryLimit } else { '256MB' }
            description = if ($statement.PSObject.Properties.Name -contains 'description') { [string]$statement.description } else { '' }
            inputFormat = if ($statement.PSObject.Properties.Name -contains 'inputFormat') { [string]$statement.inputFormat } else { '' }
            outputFormat = if ($statement.PSObject.Properties.Name -contains 'outputFormat') { [string]$statement.outputFormat } else { '' }
            notes = if ($statement.PSObject.Properties.Name -contains 'notes') { [string]$statement.notes } else { '' }
            samples = if ($statement.PSObject.Properties.Name -contains 'samples') { @($statement.samples) } else { @() }
            statementImages = if ($statement.PSObject.Properties.Name -contains 'statementImages') { @($statement.statementImages) } else { @() }
            cases = $cases
            tags = if ($statement.PSObject.Properties.Name -contains 'tags') { @([string[]]@($statement.tags)) } else { @('导入题库') }
            dataHints = if ($statement.PSObject.Properties.Name -contains 'dataHints') { @([string[]]@($statement.dataHints)) } else { @('请以导入题库中的约定为准') }
            restrictions = if ($statement.PSObject.Properties.Name -contains 'restrictions') { @([string[]]@($statement.restrictions)) } else { @() }
            supportedLanguages = if ($statement.PSObject.Properties.Name -contains 'supportedLanguages') { @([string[]]@($statement.supportedLanguages)) } else { @('c','cpp','java','python') }
            draftWarnings = if ($statement.PSObject.Properties.Name -contains 'draftWarnings') { @([string[]]@($statement.draftWarnings)) } else { @() }
        }
        $problems += (Convert-PackageProblemToRuntimeProblem -Problem $problem)
    }
    return @($problems)
}

function Convert-TextBytesToString {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes) { return '' }
    $text = [System.Text.Encoding]::UTF8.GetString($Bytes)
    if ($text -match [char]0xFFFD) {
        $text = [System.Text.Encoding]::Default.GetString($Bytes)
    }
    return (Clean-Text $text)
}

function Extract-DocxTextFromBytes {
    param([byte[]]$Bytes)
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
    $stream = New-Object System.IO.MemoryStream(,$Bytes)
    try {
        $zip = New-Object System.IO.Compression.ZipArchive($stream, [System.IO.Compression.ZipArchiveMode]::Read)
        $entry = $zip.GetEntry('word/document.xml')
        if ($null -eq $entry) { return '' }
        $reader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
        try {
            $xml = $reader.ReadToEnd()
        }
        finally {
            $reader.Dispose()
        }
        $text = $xml -replace '<w:p[^>]*>', "`n" -replace '<[^>]+>', ' '
        return (Clean-Text ([System.Net.WebUtility]::HtmlDecode($text)))
    }
    finally {
        if ($zip) { $zip.Dispose() }
        $stream.Dispose()
    }
}

function Await-WinRtTask {
    param($Operation)
    $task = [System.WindowsRuntimeSystemExtensions]::AsTask($Operation)
    $task.Wait()
    if ($task.GetType().FullName -like 'System.Threading.Tasks.Task`1*') { return $task.Result }
    return $null
}

function Extract-ImageTextFromBytes {
    param([byte[]]$Bytes,[string]$Extension)
    Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
    $tempFile = Join-Path ([System.IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N') + $Extension)
    try {
        [System.IO.File]::WriteAllBytes($tempFile, $Bytes)
        $file = Await-WinRtTask ([Windows.Storage.StorageFile]::GetFileFromPathAsync($tempFile))
        $stream = Await-WinRtTask ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read))
        $decoder = Await-WinRtTask ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream))
        $bitmap = Await-WinRtTask ($decoder.GetSoftwareBitmapAsync())
        $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
        if ($null -eq $engine) { throw '当前系统不可用 Windows OCR。' }
        $result = Await-WinRtTask ($engine.RecognizeAsync($bitmap))
        return (Clean-Text $result.Text)
    }
    finally {
        if (Test-Path -LiteralPath $tempFile) { Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue }
    }
}

function Convert-UploadItemToRawText {
    param([pscustomobject]$Item)
    $kind = [string]$Item.kind
    if ($kind -eq 'text') {
        return [pscustomobject]@{ name = [string]$Item.name; rawText = Clean-Text ([string]$Item.text) }
    }

    $bytes = [Convert]::FromBase64String([string]$Item.contentBase64)
    $extension = [System.IO.Path]::GetExtension([string]$Item.name).ToLowerInvariant()

    if ($kind -eq 'image' -or $extension -in @('.png','.jpg','.jpeg','.bmp','.gif','.webp')) {
        $rawText = Extract-ImageTextFromBytes -Bytes $bytes -Extension $extension
        return [pscustomobject]@{ name = [string]$Item.name; rawText = $rawText }
    }

    if ($extension -eq '.docx') {
        $rawText = Extract-DocxTextFromBytes -Bytes $bytes
        return [pscustomobject]@{ name = [string]$Item.name; rawText = $rawText }
    }

    if ($extension -in @('.txt','.md','.json','.csv','.xml','.html','.htm','.yaml','.yml','.log','.ini')) {
        $rawText = Convert-TextBytesToString -Bytes $bytes
        return [pscustomobject]@{ name = [string]$Item.name; rawText = $rawText }
    }

    throw "暂不支持的文件格式: $extension"
}

function Import-RawItemsAsProblems {
    param([object[]]$Items,[string]$Mode,[string]$ConfigPath)
    $workspaceDir = Join-Path ([System.IO.Path]::GetTempPath()) ('oj_library_' + [Guid]::NewGuid().ToString('N'))
    $sourceDir = Join-Path $workspaceDir 'source'
    $draftDir = Join-Path $workspaceDir 'draft'
    $tasksDir = Join-Path $workspaceDir 'tasks'
    $llmJsonDir = Join-Path $workspaceDir 'llm_json'
    $packageDir = Join-Path $workspaceDir 'package'
    New-Item -ItemType Directory -Path $sourceDir -Force | Out-Null
    try {
        $index = 1
        foreach ($item in @($Items)) {
            $raw = Convert-UploadItemToRawText -Item $item
            $safeName = ([System.IO.Path]::GetFileNameWithoutExtension([string]$raw.name) -replace '[^A-Za-z0-9_\-\u4e00-\u9fa5]', '_')
            if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = 'problem_' + $index }
            Set-Content -LiteralPath (Join-Path $sourceDir ($safeName + '.txt')) -Value ([string]$raw.rawText) -Encoding UTF8 -NoNewline
            $index += 1
        }

        if ($Mode -eq 'ai') {
            & (Join-Path $Root 'scripts\build_llm_tasks_from_raw.ps1') -SourceDir $sourceDir -OutputDir $tasksDir -PackageName '导入任务'
            & (Join-Path $Root 'scripts\invoke_llm_tasks.ps1') -TaskDir $tasksDir -OutputDir $llmJsonDir -ConfigPath $ConfigPath
            & (Join-Path $Root 'scripts\build_package_from_llm_json.ps1') -SourceDir $llmJsonDir -OutputDir $packageDir -PackageName '导入题库' -CleanOutput
            return @(Read-PackageProblemsFromDirectory -PackageDir $packageDir)
        }

        & (Join-Path $Root 'scripts\build_oj_draft_from_raw.ps1') -SourceDir $sourceDir -OutputDir $draftDir -PackageName '草稿题库' -CleanOutput
        return @(Read-PackageProblemsFromDirectory -PackageDir $draftDir)
    }
    finally {
        if (Test-Path -LiteralPath $workspaceDir) { Remove-Item -LiteralPath $workspaceDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

function Get-Problems {
    if ($null -eq $script:ProblemsCache) {
        $store = Get-LibraryStore
        $selectedSet = @([string[]]@($store.selectedProblemIds))
        $active = @($store.problems | Where-Object { $selectedSet -contains [string]$_.libraryProblemId })
        $runtimeProblems = @()
        $index = 1
        foreach ($problem in $active) {
            $runtimeProblems += (Convert-ToRuntimeProblem -LibraryProblem $problem -Id $index)
            $index += 1
        }
        $script:ProblemsCache = $runtimeProblems
    }
    return $script:ProblemsCache
}

function Get-Problem {
    param([int]$Id)
    return (Get-Problems | Where-Object { [int]$_.id -eq $Id } | Select-Object -First 1)
}

function Convert-ToResponseProblem {
    param([pscustomobject]$Problem)

    return [pscustomobject]@{
        id                 = [int]$Problem.id
        code               = [string]$Problem.code
        title              = [string]$Problem.title
        score              = [int]$Problem.score
        full_score         = [int]$Problem.full_score
        source             = [string]$Problem.source
        timeLimit          = [string]$Problem.timeLimit
        memoryLimit        = [string]$Problem.memoryLimit
        description        = [string]$Problem.description
        inputFormat        = [string]$Problem.inputFormat
        outputFormat       = [string]$Problem.outputFormat
        notes              = [string]$Problem.notes
        tags               = @([string[]]@($Problem.tags))
        dataHints          = @([string[]]@($Problem.dataHints))
        restrictions       = @([string[]]@($Problem.restrictions))
        supportedLanguages = @([string[]]@($Problem.supportedLanguages))
        statementImages    = @(
            foreach ($image in @($Problem.statementImages)) {
                [pscustomobject]@{
                    src = [string]$image.src
                    alt = [string]$image.alt
                    caption = [string]$image.caption
                }
            }
        )
        samples            = @(
            foreach ($sample in @($Problem.samples)) {
                [pscustomobject]@{
                    title       = [string]$sample.title
                    description = [string]$sample.description
                    input       = [string]$sample.input
                    output      = [string]$sample.output
                }
            }
        )
    }
}

function Convert-ToJudgeProblem {
    param([pscustomobject]$Problem)

    return [pscustomobject]@{
        id           = [int]$Problem.id
        code         = [string]$Problem.code
        title        = [string]$Problem.title
        score        = [int]$Problem.score
        full_score   = [int]$Problem.full_score
        timeLimit    = [string]$Problem.timeLimit
        memoryLimit  = [string]$Problem.memoryLimit
        description  = [string]$Problem.description
        inputFormat  = [string]$Problem.inputFormat
        outputFormat = [string]$Problem.outputFormat
        notes        = [string]$Problem.notes
        tags         = @([string[]]@($Problem.tags))
        dataHints    = @([string[]]@($Problem.dataHints))
        restrictions = @([string[]]@($Problem.restrictions))
        supportedLanguages = @([string[]]@($Problem.supportedLanguages))
        samples      = @(
            foreach ($sample in @($Problem.samples)) {
                [pscustomobject]@{
                    title       = [string]$sample.title
                    description = [string]$sample.description
                    input       = [string]$sample.input
                    output      = [string]$sample.output
                }
            }
        )
        cases        = @(
            foreach ($case in @($Problem.cases)) {
                [pscustomobject]@{
                    name        = [string]$case.name
                    description = [string]$case.description
                    points      = [int]$case.points
                    input       = [string]$case.input
                    expected    = [string]$case.expected
                }
            }
        )
    }
}

function Remove-CodeNoise {
    param([string]$Code)
    $text = [string]$Code
    if ([string]::IsNullOrWhiteSpace($text)) { return '' }

    # Strip comments and string/char literals before lightweight pattern checks.
    $text = [regex]::Replace($text, '(?s)/\*.*?\*/', ' ')
    $text = [regex]::Replace($text, '(?m)//.*$', ' ')
    $text = [regex]::Replace($text, '(?s)"(?:\\.|[^"\\])*"', '""')
    $text = [regex]::Replace($text, "(?s)'(?:\\.|[^'\\])*'", "''")
    return $text
}

function Test-DirectRecursion {
    param([string]$Code)
    $cleanCode = Remove-CodeNoise -Code $Code
    if ([string]::IsNullOrWhiteSpace($cleanCode)) { return $false }

    $signaturePattern = '(?ms)(?:^|[;}\s])(?:template\s*<[^>]+>\s*)?(?:[\w:<>,~\*&\s]+?)\s+([A-Za-z_]\w*)\s*\([^;{}()]*\)\s*\{'
    $matches = [regex]::Matches($cleanCode, $signaturePattern)

    foreach ($match in $matches) {
        $name = [string]$match.Groups[1].Value
        if ([string]::IsNullOrWhiteSpace($name) -or $name -eq 'if' -or $name -eq 'for' -or $name -eq 'while' -or $name -eq 'switch') {
            continue
        }

        $braceIndex = $cleanCode.IndexOf('{', $match.Index)
        if ($braceIndex -lt 0) { continue }

        $depth = 0
        $endIndex = -1
        for ($i = $braceIndex; $i -lt $cleanCode.Length; $i++) {
            if ($cleanCode[$i] -eq '{') { $depth += 1 }
            elseif ($cleanCode[$i] -eq '}') {
                $depth -= 1
                if ($depth -eq 0) {
                    $endIndex = $i
                    break
                }
            }
        }

        if ($endIndex -le $braceIndex) { continue }
        $body = $cleanCode.Substring($braceIndex + 1, $endIndex - $braceIndex - 1)
        if ($body -match ('\b' + [regex]::Escape($name) + '\s*\(')) {
            return $true
        }
    }

    return $false
}

function Get-MaxNumericConstraint {
    param([pscustomobject]$Problem)
    $sources = @()
    $sources += @($Problem.dataHints)
    $sources += @($Problem.restrictions)
    $sources += @($Problem.description)
    $sources += @($Problem.inputFormat)
    $sources += @($Problem.outputFormat)
    $sources += @($Problem.notes)
    $sources += @($Problem.samples | ForEach-Object { $_.description })

    $maxValue = 0
    foreach ($source in $sources) {
        foreach ($match in [regex]::Matches([string]$source, '\d{4,}')) {
            $value = 0
            if ([int]::TryParse($match.Value, [ref]$value) -and $value -gt $maxValue) {
                $maxValue = $value
            }
        }
    }
    return $maxValue
}

function Get-LoopNestingDepth {
    param([string]$Code)
    $text = Remove-CodeNoise -Code $Code
    if ([string]::IsNullOrWhiteSpace($text)) { return 0 }

    $stack = New-Object System.Collections.Generic.List[object]
    $maxDepth = 0
    $i = 0

    while ($i -lt $text.Length) {
        $remaining = $text.Substring($i)
        $loopMatch = [regex]::Match($remaining, '^(for|while)\b')
        if ($loopMatch.Success) {
            $i += $loopMatch.Length
            while ($i -lt $text.Length -and [char]::IsWhiteSpace($text[$i])) { $i += 1 }
            if ($i -lt $text.Length -and $text[$i] -eq '(') {
                $parenDepth = 0
                while ($i -lt $text.Length) {
                    if ($text[$i] -eq '(') { $parenDepth += 1 }
                    elseif ($text[$i] -eq ')') {
                        $parenDepth -= 1
                        if ($parenDepth -eq 0) {
                            $i += 1
                            break
                        }
                    }
                    $i += 1
                }
            }
            while ($i -lt $text.Length -and [char]::IsWhiteSpace($text[$i])) { $i += 1 }
            if ($i -lt $text.Length -and $text[$i] -eq '{') {
                $stack.Add([pscustomobject]@{ isLoop = $true })
                $depth = @($stack | Where-Object { $_.isLoop }).Count
                if ($depth -gt $maxDepth) { $maxDepth = $depth }
                $i += 1
                continue
            }
        }

        if ($text[$i] -eq '{') {
            $stack.Add([pscustomobject]@{ isLoop = $false })
        }
        elseif ($text[$i] -eq '}') {
            if ($stack.Count -gt 0) {
                $stack.RemoveAt($stack.Count - 1)
            }
        }
        $i += 1
    }

    return $maxDepth
}

function Test-LinkedListSubstitution {
    param([pscustomobject]$Problem,[string]$Language,[string]$Code)
    $normalizedLanguage = ([string]$Language).ToLowerInvariant()
    $restrictionText = ((@($Problem.restrictions) + @($Problem.tags)) -join ' ')
    if ($restrictionText -notmatch '链表') { return $false }

    $cleanCode = Remove-CodeNoise -Code $Code
    switch ($normalizedLanguage) {
        'cpp' {
            return ($cleanCode -match '#include\s*<(vector|list|deque|forward_list|map|set|unordered_map|unordered_set)>' -or
                $cleanCode -match '\bstd::(vector|list|deque|forward_list|map|set|unordered_map|unordered_set)\b' -or
                $cleanCode -match '\b(vector|list|deque|forward_list|map|set|unordered_map|unordered_set)\s*<')
        }
        'java' {
            return ($cleanCode -match '\b(ArrayList|LinkedList|List|Deque|Queue|Stack|HashMap|HashSet|TreeMap|TreeSet)\b')
        }
        'python' {
            return ($cleanCode -match '\b(list|dict|set|deque)\s*\(' -or
                $cleanCode -match '\[\]' -or
                $cleanCode -match '\.append\s*\(')
        }
        default {
            return $false
        }
    }
}

function Test-OrderedStructureBruteforce {
    param([pscustomobject]$Problem,[int]$LoopDepth)
    if ($LoopDepth -lt 2) { return $false }

    $tagsText = (@($Problem.tags) -join ' ')
    $titleText = [string]$Problem.title
    $isOrderedProblem = ($tagsText -match '有序表|查找|集合运算') -or ($titleText -match '递增|递减|有序|第 k|第k')
    $needsLinearOrLog = $titleText -match '并集|交集|差集|合并|第 k|第k|第 k 小|第k小'

    return ($isOrderedProblem -and $needsLinearOrLog)
}

function Test-CodeRestrictions {
    param([pscustomobject]$Problem,[string]$Language,[string]$Code)
    $violations = New-Object System.Collections.Generic.List[string]
    $normalizedLanguage = ([string]$Language).ToLowerInvariant()
    $codeText = [string]$Code
    $supportedLanguages = @(
        foreach ($item in @($Problem.supportedLanguages)) {
            if ($null -ne $item) { ([string]$item).ToLowerInvariant() }
        }
    )

    if (@($supportedLanguages).Count -gt 0 -and ($supportedLanguages -notcontains $normalizedLanguage)) {
        $violations.Add("当前题目不支持语言: $Language")
    }

    $maxConstraint = Get-MaxNumericConstraint -Problem $Problem
    $loopDepth = Get-LoopNestingDepth -Code $codeText

    foreach ($restriction in @($Problem.restrictions)) {
        if ($normalizedLanguage -eq 'cpp' -and $restriction -match 'STL|标准模板库') {
            if ($codeText -match '#include\s*<bits/stdc\+\+\.h>|#include\s*<vector>|#include\s*<map>|#include\s*<set>|#include\s*<queue>|#include\s*<stack>|#include\s*<deque>|#include\s*<unordered|#include\s*<algorithm>|using\s+namespace\s+std|std::vector|std::map|std::set|std::queue|std::stack|std::deque|unordered_map|unordered_set|sort\s*\(|lower_bound\s*\(|upper_bound\s*\(') {
                $violations.Add('违反 STL 限制')
            }
        }
        if ($restriction -match '递归') {
            if (Test-DirectRecursion -Code $codeText) {
                $violations.Add('检测到直接递归调用，可能违反递归限制')
            }
        }
    }

    if (Test-LinkedListSubstitution -Problem $Problem -Language $normalizedLanguage -Code $codeText) {
        $violations.Add('链表题检测到容器直接替代实现，可能违反实现要求')
    }

    if ($maxConstraint -ge 100000 -and $loopDepth -ge 2) {
        $violations.Add("输入规模可能达到 $maxConstraint，检测到二重及以上循环，可能不满足复杂度要求")
    }

    if (Test-OrderedStructureBruteforce -Problem $Problem -LoopDepth $loopDepth) {
        $violations.Add('有序结构题检测到二重及以上循环，可能未利用有序性质，复杂度风险较高')
    }

    return @($violations | Select-Object -Unique)
}

function Get-SourceFileName {
    param([string]$Language)
    switch (([string]$Language).ToLowerInvariant()) {
        'c' { return 'Main.c' }
        'cpp' { return 'Main.cpp' }
        'java' { return 'Main.java' }
        'python' { return 'Main.py' }
        default { throw "不支持的语言: $Language" }
    }
}

function Invoke-RealJudge {
    param([int]$ProblemId,[string]$Language,[string]$Code)
    $problem = Get-Problem -Id $ProblemId
    if (-not $problem) {
        return [pscustomobject]@{ error = '题目不存在' }
    }

    $violations = Test-CodeRestrictions -Problem $problem -Language $Language -Code $Code
    if (@($violations).Count -gt 0) {
        return [pscustomobject]@{
            ok = $false
            mode = 'real'
            compiled = $false
            score = 0
            totalScore = [int]$problem.full_score
            lastSubmitTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            headline = '不通过'
            compilerMessage = ($violations -join "`n")
            summary = [pscustomobject]@{ tests = @($problem.cases).Count; memory = '-'; cpu = '-'; wall = '-' }
            tests = @()
        }
    }

    $normalizedLanguage = ([string]$Language).ToLowerInvariant()
    $submitDir = Join-Path $ScriptRoot ('submit_' + [DateTime]::Now.ToString('yyyyMMdd_HHmmss_fff'))
    $sourcePath = Join-Path $submitDir (Get-SourceFileName -Language $normalizedLanguage)
    $outputPath = Join-Path $submitDir 'result.json'
    $problemPath = Join-Path $submitDir 'problem.json'
    New-Item -ItemType Directory -Force -Path $submitDir | Out-Null

    try {
        Write-Utf8NoBomFile -Path $sourcePath -Content $Code
        (Convert-ToJudgeProblem $problem) | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $problemPath -Encoding UTF8 -NoNewline
        $judgeScript = Join-Path $ScriptRoot 'real_judge.ps1'
        $arguments = '-ExecutionPolicy Bypass -File "' + $judgeScript + '" -Problem ' + $ProblemId + ' -Language "' + $normalizedLanguage + '" -SourcePath "' + $sourcePath + '" -JsonOutput -OutputPath "' + $outputPath + '" -PackageJsonPath "' + $problemPath + '"'
        $result = Invoke-ProcessText -FilePath 'powershell.exe' -Arguments $arguments -TimeoutMs 120000
        if ($result.TimedOut) {
            return [pscustomobject]@{ ok = $false; mode = 'real'; compiled = $false; score = 0; totalScore = [int]$problem.full_score; lastSubmitTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); headline = '评测超时'; compilerMessage = '判题脚本执行超时。'; summary = [pscustomobject]@{ tests = @($problem.cases).Count; memory = '-'; cpu = '-'; wall = '-' }; tests = @() }
        }
        if (-not (Test-Path -LiteralPath $outputPath)) {
            return [pscustomobject]@{ ok = $false; mode = 'real'; compiled = $false; score = 0; totalScore = [int]$problem.full_score; lastSubmitTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); headline = '评测失败'; compilerMessage = if ($result.StdErr) { $result.StdErr.Trim() } else { '真实判题脚本没有产出结果文件。' }; summary = [pscustomobject]@{ tests = @($problem.cases).Count; memory = '-'; cpu = '-'; wall = '-' }; tests = @() }
        }
        return (Get-Content -LiteralPath $outputPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    finally {
        if (Test-Path -LiteralPath $submitDir) {
            Remove-Item -LiteralPath $submitDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Read-Request {
    param([System.Net.Sockets.TcpClient]$Client)
    $stream = $Client.GetStream()
    $headerBuffer = New-Object System.Collections.Generic.List[byte]
    while ($true) {
        $b = $stream.ReadByte()
        if ($b -lt 0) { break }
        $headerBuffer.Add([byte]$b)
        $count = $headerBuffer.Count
        if ($count -ge 4 -and $headerBuffer[$count-4] -eq 13 -and $headerBuffer[$count-3] -eq 10 -and $headerBuffer[$count-2] -eq 13 -and $headerBuffer[$count-1] -eq 10) { break }
    }
    if ($headerBuffer.Count -eq 0) { return $null }
    $headerText = $Utf8.GetString($headerBuffer.ToArray())
    $headerLines = $headerText -split "\r?\n"
    $requestLine = $headerLines[0]
    if ([string]::IsNullOrWhiteSpace($requestLine)) { return $null }
    $parts = $requestLine.Split(' ')
    $method = $parts[0]
    $path = $parts[1]
    $headers = @{}
    foreach ($line in $headerLines[1..($headerLines.Count - 1)]) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $pair = $line.Split(':', 2)
        if ($pair.Count -eq 2) { $headers[$pair[0].Trim()] = $pair[1].Trim() }
    }
    $body = ''
    $contentLength = if ($headers.ContainsKey('Content-Length')) { [int]$headers['Content-Length'] } else { 0 }
    if ($contentLength -gt 0) {
        $bytes = New-Object byte[] $contentLength
        $read = 0
        while ($read -lt $contentLength) {
            $chunk = $stream.Read($bytes, $read, $contentLength - $read)
            if ($chunk -le 0) { break }
            $read += $chunk
        }
        if ($read -gt 0) { $body = $Utf8.GetString($bytes,0,$read) }
    }
    return [pscustomobject]@{ stream=$stream; method=$method; path=([System.Uri]::UnescapeDataString(($path -split '\?')[0])); headers=$headers; body=$body }
}

function Serve-Static {
    param([System.IO.Stream]$Stream,[string]$Path)
    $baseRoot = $FrontendRoot
    $fallbackToIndex = $true
    $relative = if ($Path -eq '/') { 'index.html' } else { $Path.TrimStart('/') }
    if ($Path.StartsWith('/problem-assets/')) {
        $baseRoot = $ProblemAssetsRoot
        $fallbackToIndex = $false
        $relative = $Path.Substring('/problem-assets/'.Length)
    }
    $relative = $relative -replace '/', '\\'
    $fullPath = Join-Path $baseRoot $relative
    $resolvedBase = [System.IO.Path]::GetFullPath($baseRoot)
    $resolvedPath = [System.IO.Path]::GetFullPath($fullPath)
    if (-not $resolvedPath.StartsWith($resolvedBase, [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ($Utf8.GetBytes('Not Found'))
        return
    }
    if (-not (Test-Path -LiteralPath $resolvedPath) -or (Get-Item -LiteralPath $resolvedPath).PSIsContainer) {
        if ($fallbackToIndex) {
            $resolvedPath = Join-Path $FrontendRoot 'index.html'
        }
        else {
            Write-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ($Utf8.GetBytes('Not Found'))
            return
        }
    }
    Write-HttpResponse -Stream $Stream -StatusCode 200 -ContentType (Get-ContentType $resolvedPath) -Body ([System.IO.File]::ReadAllBytes($resolvedPath))
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
$listener.Start()
Write-Host "OJ 服务已启动: http://127.0.0.1:$Port"

try {
    while ($true) {
        if (-not $listener.Pending()) {
            Start-Sleep -Milliseconds 250
            if (((Get-Date) - $script:LastHeartbeat).TotalSeconds -gt 1800) { break }
            continue
        }
        $client = $listener.AcceptTcpClient()
        $script:LastHeartbeat = Get-Date
        try {
            $request = Read-Request -Client $client
            if ($null -eq $request) { continue }
            if ($request.path -eq '/api/ping' -and $request.method -eq 'POST') {
                $script:LastHeartbeat = Get-Date
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true }
                continue
            }
            if ($request.path -eq '/api/problems' -and $request.method -eq 'GET') {
                $items = @(foreach ($problem in Get-Problems) { [pscustomobject]@{ id=$problem.id; code=$problem.code; title=$problem.title; score=$problem.score; tags=@($problem.tags); timeLimit=$problem.timeLimit; memoryLimit=$problem.memoryLimit } })
                Write-JsonArrayResponse -Stream $request.stream -Items $items
                continue
            }
            if ($request.path -eq '/api/library' -and $request.method -eq 'GET') {
                Write-JsonResponse -Stream $request.stream -Payload (Get-LibraryState)
                continue
            }
            if ($request.path -eq '/api/library/folders' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $folder = Add-LibraryFolder -FolderName ([string]$payload.folderName)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; folderId = $folder.folderId; name = $folder.name }
                continue
            }
            if ($request.path -eq '/api/library/folders/rename' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $folder = Rename-LibraryFolder -FolderId ([string]$payload.folderId) -FolderName ([string]$payload.folderName)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; folderId = $folder.folderId; name = $folder.name }
                continue
            }
            if ($request.path -eq '/api/library/folders/delete' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $result = Remove-LibraryFolder -FolderId ([string]$payload.folderId)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; removedProblemCount = $result.removedProblemCount }
                continue
            }
            if ($request.path -eq '/api/library/problems/rename' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $problem = Rename-LibraryProblem -LibraryProblemId ([string]$payload.libraryProblemId) -Title ([string]$payload.title)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; libraryProblemId = $problem.libraryProblemId; title = $problem.title }
                continue
            }
            if ($request.path -eq '/api/library/problems/delete' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $problem = Remove-LibraryProblem -LibraryProblemId ([string]$payload.libraryProblemId)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; title = $problem.title }
                continue
            }
            if ($request.path -eq '/api/library/problems/copy' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $problem = Copy-LibraryProblem -LibraryProblemId ([string]$payload.libraryProblemId) -TargetFolderId ([string]$payload.targetFolderId)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; title = $problem.title; folderId = $problem.folderId }
                continue
            }
            if ($request.path -eq '/api/library/problems/move' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $problem = Move-LibraryProblem -LibraryProblemId ([string]$payload.libraryProblemId) -TargetFolderId ([string]$payload.targetFolderId)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; title = $problem.title; folderId = $problem.folderId }
                continue
            }
            if ($request.path -eq '/api/library/select' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $store = Set-LibrarySelection -SelectedProblemIds @($payload.selectedProblemIds)
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; selectedCount = @($store.selectedProblemIds).Count }
                continue
            }
            if ($request.path -eq '/api/library/import-package' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $problems = @(
                    foreach ($problem in @($payload.packageData.problems)) {
                        Convert-PackageProblemToRuntimeProblem -Problem $problem
                    }
                )
                $targetFolderId = Get-PayloadString -Payload $payload -Name 'targetFolderId'
                $result = Add-LibraryProblems -FolderName ([string]$payload.folderName) -FolderKind 'package' -SourceType 'package' -SourceName ([string]$payload.packageData.name) -Problems $problems -SelectAdded:([bool]$payload.selectAdded) -FolderId $targetFolderId
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; folderId = $result.folder.folderId; count = @($result.problems).Count }
                continue
            }
            if ($request.path -eq '/api/library/import-raw' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $mode = if ([string]::IsNullOrWhiteSpace([string]$payload.mode)) { 'draft' } else { ([string]$payload.mode).ToLowerInvariant() }
                $defaultConfig = Join-Path $Root 'config\model_provider.deepseek_chat.ready.json'
                if (-not (Test-Path -LiteralPath $defaultConfig)) { $defaultConfig = Join-Path $Root 'config\model_provider.template.json' }
                $problems = Import-RawItemsAsProblems -Items @($payload.items) -Mode $mode -ConfigPath $defaultConfig
                $targetFolderId = if (($payload.PSObject.Properties.Name -contains 'targetFolderId')) { [string]$payload.targetFolderId } else { '' }
                $targetFolderId = Get-PayloadString -Payload $payload -Name 'targetFolderId'
                $result = Add-LibraryProblems -FolderName ([string]$payload.folderName) -FolderKind 'raw' -SourceType $mode -SourceName ([string]$payload.folderName) -Problems $problems -SelectAdded:([bool]$payload.selectAdded) -FolderId $targetFolderId
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; folderId = $result.folder.folderId; count = @($result.problems).Count; mode = $mode }
                continue
            }
            if ($request.path -eq '/api/import-package' -and $request.method -eq 'POST') {
                $payload = $request.body | ConvertFrom-Json
                $problems = @(
                    foreach ($problem in @($payload.problems)) {
                        Convert-PackageProblemToRuntimeProblem -Problem $problem
                    }
                )
                $result = Add-LibraryProblems -FolderName ([string]$payload.name) -FolderKind 'package' -SourceType 'package' -SourceName ([string]$payload.name) -Problems $problems -SelectAdded
                Write-JsonResponse -Stream $request.stream -Payload @{ ok = $true; name = $payload.name; count = @($result.problems).Count }
                continue
            }
            if ($request.path -match '^/api/problems/(\d+)$' -and $request.method -eq 'GET') {
                $problem = Get-Problem -Id ([int]$Matches[1])
                if ($problem) { Write-JsonResponse -Stream $request.stream -Payload (Convert-ToResponseProblem $problem) } else { Write-JsonResponse -Stream $request.stream -Payload @{ error='题目不存在' } -StatusCode 404 }
                continue
            }
            if ($request.path -eq '/api/judge' -and $request.method -eq 'POST') {
                $payload = if ($request.body) { $request.body | ConvertFrom-Json } else { $null }
                $result = Invoke-RealJudge -ProblemId ([int]$payload.problemId) -Language ([string]$payload.language) -Code ([string]$payload.code)
                Write-JsonResponse -Stream $request.stream -Payload $result
                continue
            }
            Serve-Static -Stream $request.stream -Path $request.path
        }
        catch {
            try { Write-JsonResponse -Stream $client.GetStream() -Payload @{ error='服务内部错误'; message=$_.Exception.Message; trace=$_.ScriptStackTrace; position=$_.InvocationInfo.PositionMessage } -StatusCode 500 } catch {}
        }
        finally { $client.Close() }
    }
}
finally { $listener.Stop() }
