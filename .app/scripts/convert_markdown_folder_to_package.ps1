param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [string]$PackageName = "导入题库",

    [switch]$CleanOutput
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Clean-Text {
    param([string]$Text)
    if ($null -eq $Text) { return "" }
    $value = [string]$Text
    $value = $value -replace '^\s*```[a-zA-Z0-9_-]*\s*', ''
    $value = $value -replace '\s*```\s*$', ''
    $value = $value -replace '[``‘’]', ''
    return $value.Trim()
}

function Get-Section {
    param(
        [string]$Body,
        [string[]]$Labels
    )
    foreach ($label in $Labels) {
        $pattern = "【$([regex]::Escape($label))】\s*(.*?)(?=\r?\n【|$)"
        $match = [regex]::Match($Body, $pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if ($match.Success) {
            return (Clean-Text $match.Groups[1].Value)
        }
    }
    return ""
}

function Get-IndexedPairs {
    param(
        [string]$Body,
        [string[]]$InputPrefixes,
        [string[]]$OutputPrefixes,
        [string[]]$DescPrefixes
    )

    $pairs = @()
    for ($i = 1; $i -le 50; $i++) {
        $input = ""
        foreach ($prefix in $InputPrefixes) {
            $input = Get-Section -Body $Body -Labels @("$prefix$i")
            if ($input) { break }
        }

        $output = ""
        foreach ($prefix in $OutputPrefixes) {
            $output = Get-Section -Body $Body -Labels @("$prefix$i")
            if ($output) { break }
        }

        $description = ""
        foreach ($prefix in $DescPrefixes) {
            $description = Get-Section -Body $Body -Labels @("$prefix$i")
            if ($description) { break }
        }

        if (-not $input -and -not $output) {
            continue
        }

        $pairs += [pscustomobject]@{
            index       = $i
            input       = $input
            output      = $output
            description = $description
        }
    }
    return $pairs
}

function Build-ProblemObject {
    param(
        [int]$Id,
        [string]$Title,
        [string]$Body
    )

    $description = Get-Section -Body $Body -Labels @("问题描述", "题目描述")
    $inputFormat = Get-Section -Body $Body -Labels @("输入格式", "输入说明")
    $outputFormat = Get-Section -Body $Body -Labels @("输出格式", "输出说明")
    $notes = Get-Section -Body $Body -Labels @("样例说明", "说明", "备注")
    $timeLimit = Get-Section -Body $Body -Labels @("时间限制")
    $memoryLimit = Get-Section -Body $Body -Labels @("内存限制")
    $code = Get-Section -Body $Body -Labels @("题目编号", "题号", "编号")

    if (-not $code) {
        $code = "P{0:d4}" -f $Id
    }
    if (-not $timeLimit) {
        $timeLimit = "1000ms"
    }
    if (-not $memoryLimit) {
        $memoryLimit = "256MB"
    }

    $samples = @(Get-IndexedPairs -Body $Body -InputPrefixes @("样例输入", "输入样例") -OutputPrefixes @("样例输出", "输出样例") -DescPrefixes @("样例说明", "样例描述"))
    if (@($samples).Count -eq 0) {
        $singleSampleInput = Get-Section -Body $Body -Labels @("样例输入", "输入样例")
        $singleSampleOutput = Get-Section -Body $Body -Labels @("样例输出", "输出样例")
        if ($singleSampleInput -or $singleSampleOutput) {
            $samples = @([pscustomobject]@{
                index       = 1
                input       = $singleSampleInput
                output      = $singleSampleOutput
                description = Get-Section -Body $Body -Labels @("样例说明")
            })
        }
    }

    $tests = @(Get-IndexedPairs -Body $Body -InputPrefixes @("测试输入", "测试点输入") -OutputPrefixes @("测试输出", "测试点输出") -DescPrefixes @("测试说明", "测试点说明"))
    if (@($tests).Count -eq 0 -and @($samples).Count -gt 0) {
        $tests = @(
            foreach ($sample in $samples) {
                [pscustomobject]@{
                    index       = $sample.index
                    input       = $sample.input
                    output      = $sample.output
                    description = if ($sample.description) { $sample.description } else { "由样例生成" }
                }
            }
        )
    }

    if (@($tests).Count -eq 0) {
        $tests = @([pscustomobject]@{
            index       = 1
            input       = ""
            output      = ""
            description = "空测试点"
        })
    }

    return [pscustomobject]@{
        id           = $Id
        code         = $code
        title        = $Title
        score        = @($tests).Count
        full_score   = @($tests).Count
        timeLimit    = $timeLimit
        memoryLimit  = $memoryLimit
        description  = $description
        inputFormat  = $inputFormat
        outputFormat = $outputFormat
        notes        = $notes
        samples      = @(
            foreach ($sample in $samples) {
                [pscustomobject]@{
                    title  = if ($sample.description) { $sample.description } else { "样例 $($sample.index)" }
                    input  = $sample.input
                    output = $sample.output
                }
            }
        )
        cases        = @(
            foreach ($test in $tests) {
                [pscustomobject]@{
                    name        = "case{0:d2}" -f $test.index
                    description = if ($test.description) { $test.description } else { "测试点 $($test.index)" }
                    points      = 1
                    input       = [string]$test.input
                    expected    = [string]$test.output
                }
            }
        )
    }
}

function Parse-ProblemBlocks {
    param(
        [string]$Text,
        [string]$DefaultTitle,
        [int]$StartId
    )

    $blocks = [regex]::Matches($Text, '(?ms)^##\s+(\d+)\.\s+(.+?)\r?\n(.*?)(?=^##\s+\d+\.|\z)')
    if (@($blocks).Count -gt 0) {
        $items = @()
        foreach ($block in $blocks) {
            $items += [pscustomobject]@{
                id    = [int]$block.Groups[1].Value
                title = (Clean-Text $block.Groups[2].Value)
                body  = $block.Groups[3].Value.Trim()
            }
        }
        return $items
    }

    return @([pscustomobject]@{
        id    = $StartId
        title = $DefaultTitle
        body  = $Text
    })
}

$resolvedSource = Resolve-Path -LiteralPath $SourceDir
$resolvedOutput = $OutputDir

if ($CleanOutput -and (Test-Path -LiteralPath $resolvedOutput)) {
    Remove-Item -LiteralPath $resolvedOutput -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $resolvedOutput | Out-Null

$files = Get-ChildItem -LiteralPath $resolvedSource -File | Where-Object { $_.Extension -in @(".md", ".txt") } | Sort-Object Name
if (@($files).Count -eq 0) {
    throw "源目录中没有找到 .md 或 .txt 题面文件。"
}

$allProblems = @()
$nextId = 1

foreach ($file in $files) {
    $raw = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    $defaultTitle = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    $blocks = Parse-ProblemBlocks -Text $raw -DefaultTitle $defaultTitle -StartId $nextId

    foreach ($block in $blocks) {
        $problemId = if ($block.id) { [int]$block.id } else { $nextId }
        $problem = Build-ProblemObject -Id $problemId -Title $block.title -Body $block.body
        $allProblems += $problem
        $nextId = [Math]::Max($nextId, $problemId + 1)
    }
}

$allProblems = @($allProblems | Sort-Object id)

$rootManifest = @()

foreach ($problem in $allProblems) {
    $problemDir = Join-Path $resolvedOutput ("problem_{0:d2}" -f $problem.id)
    New-Item -ItemType Directory -Force -Path $problemDir | Out-Null

    $problemManifestCases = @()
    foreach ($case in $problem.cases) {
        $inputFile = $case.name + ".in"
        $outputFile = $case.name + ".out"
        Set-Content -LiteralPath (Join-Path $problemDir $inputFile) -Value $case.input -Encoding UTF8 -NoNewline
        Set-Content -LiteralPath (Join-Path $problemDir $outputFile) -Value $case.expected -Encoding UTF8 -NoNewline
        $problemManifestCases += [pscustomobject]@{
            name        = $case.name
            description = $case.description
            points      = $case.points
            input_file  = $inputFile
            output_file = $outputFile
        }
    }

    $problemStatement = [pscustomobject]@{
        id           = $problem.id
        code         = $problem.code
        title        = $problem.title
        timeLimit    = $problem.timeLimit
        memoryLimit  = $problem.memoryLimit
        description  = $problem.description
        inputFormat  = $problem.inputFormat
        outputFormat = $problem.outputFormat
        notes        = $problem.notes
        samples      = $problem.samples
    }

    $problemManifest = [pscustomobject]@{
        id         = $problem.id
        slug       = "problem_{0:d2}" -f $problem.id
        title      = $problem.title
        full_score = $problem.full_score
        cases      = $problemManifestCases
    }

    $problemStatement | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $problemDir "problem.json") -Encoding UTF8 -NoNewline
    $problemManifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $problemDir "manifest.json") -Encoding UTF8 -NoNewline

    $rootManifest += $problemManifest
}

[pscustomobject]@{
    name     = $PackageName
    problems = $rootManifest
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $resolvedOutput "manifest.json") -Encoding UTF8 -NoNewline

Write-Host "题库已生成: $resolvedOutput"
Write-Host "题目数量: $(@($allProblems).Count)"

