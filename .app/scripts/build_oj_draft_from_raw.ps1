param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [string]$PackageName = "原始题面转换草稿包",

    [switch]$CleanOutput
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Clean-Text {
    param([string]$Text)
    if ($null -eq $Text) { return "" }
    $value = [string]$Text
    $value = $value -replace '\r\n?', "`n"
    $value = $value -replace '[``‘’]', ''
    return $value.Trim()
}

function Get-Section {
    param(
        [string]$Body,
        [string[]]$Labels
    )
    foreach ($label in $Labels) {
        $pattern = "【$([regex]::Escape($label))】\s*(.*?)(?=\n【|$)"
        $match = [regex]::Match($Body, $pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if ($match.Success) {
            return (Clean-Text $match.Groups[1].Value)
        }
    }
    return ""
}

function Get-First-Paragraph {
    param([string]$Body)
    $lines = @(
        foreach ($line in (Clean-Text $Body -split "\n")) {
            $trim = $line.Trim()
            if ($trim) { $trim }
        }
    )
    if (@($lines).Count -gt 0) {
        return $lines[0]
    }
    return ""
}

function Parse-Raw-Problem {
    param(
        [int]$Id,
        [string]$Title,
        [string]$Body,
        [string]$SourceFile
    )

    $description = Get-Section -Body $Body -Labels @("问题描述", "题目描述", "描述")
    if (-not $description) {
        $description = Get-First-Paragraph -Body $Body
    }

    $inputFormat = Get-Section -Body $Body -Labels @("输入格式", "输入说明")
    $outputFormat = Get-Section -Body $Body -Labels @("输出格式", "输出说明")
    $notes = Get-Section -Body $Body -Labels @("说明", "提示", "备注", "样例说明")
    $sampleInput = Get-Section -Body $Body -Labels @("样例输入", "输入样例", "样例输入1", "输入 #1")
    $sampleOutput = Get-Section -Body $Body -Labels @("样例输出", "输出样例", "样例输出1", "输出 #1")

    $samples = @()
    if ($sampleInput -or $sampleOutput) {
        $samples += [pscustomobject]@{
            title  = "样例 1"
            input  = $sampleInput
            output = $sampleOutput
        }
    }

    $draftWarnings = @()
    if (-not $inputFormat) {
        $draftWarnings += "未识别到输入格式，需要人工补全。"
    }
    if (-not $outputFormat) {
        $draftWarnings += "未识别到输出格式，需要人工补全。"
    }
    if (-not $sampleInput -or -not $sampleOutput) {
        $draftWarnings += "未识别到完整样例，当前无法自动生成正式测试点。"
    }

    $cases = @()
    if ($sampleInput -and $sampleOutput) {
        $cases += [pscustomobject]@{
            name        = "case01"
            description = "由样例自动生成"
            points      = 1
            input       = $sampleInput
            expected    = $sampleOutput
        }
    }

    return [pscustomobject]@{
        id            = $Id
        code          = "DRAFT{0:d4}" -f $Id
        title         = $Title
        score         = [Math]::Max(1, @($cases).Count)
        full_score    = [Math]::Max(1, @($cases).Count)
        timeLimit     = "1000ms"
        memoryLimit   = "256MB"
        description   = $description
        inputFormat   = $inputFormat
        outputFormat  = $outputFormat
        notes         = $notes
        samples       = $samples
        cases         = $cases
        source        = "raw-draft"
        sourceFile    = $SourceFile
        draftWarnings = $draftWarnings
        rawBody       = Clean-Text $Body
    }
}

function Build-Draft-Package {
    param(
        [string]$ResolvedSource,
        [string]$ResolvedOutput,
        [string]$PackageTitle
    )

    $files = @(Get-ChildItem -LiteralPath $ResolvedSource -File | Where-Object { $_.Extension -in @(".md", ".txt") } | Sort-Object Name)
    if (@($files).Count -eq 0) {
        throw "源目录中没有找到 .md 或 .txt 文件。"
    }

    $problems = @()
    $index = 1

    foreach ($file in $files) {
        $raw = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        $title = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
        $problems += Parse-Raw-Problem -Id $index -Title $title -Body $raw -SourceFile $file.Name
        $index += 1
    }

    $rootManifest = @()

    foreach ($problem in $problems) {
        $problemDir = Join-Path $ResolvedOutput ("problem_{0:d2}" -f $problem.id)
        New-Item -ItemType Directory -Force -Path $problemDir | Out-Null

        $problemStatement = [pscustomobject]@{
            id            = $problem.id
            code          = $problem.code
            title         = $problem.title
            timeLimit     = $problem.timeLimit
            memoryLimit   = $problem.memoryLimit
            description   = $problem.description
            inputFormat   = $problem.inputFormat
            outputFormat  = $problem.outputFormat
            notes         = $problem.notes
            samples       = $problem.samples
            sourceFile    = $problem.sourceFile
            draftWarnings = $problem.draftWarnings
            rawBody       = $problem.rawBody
        }

        $caseManifest = @()
        if (@($problem.cases).Count -gt 0) {
            foreach ($case in $problem.cases) {
                $inputFile = $case.name + ".in"
                $outputFile = $case.name + ".out"
                Set-Content -LiteralPath (Join-Path $problemDir $inputFile) -Value $case.input -Encoding UTF8 -NoNewline
                Set-Content -LiteralPath (Join-Path $problemDir $outputFile) -Value $case.expected -Encoding UTF8 -NoNewline
                $caseManifest += [pscustomobject]@{
                    name        = $case.name
                    description = $case.description
                    points      = $case.points
                    input_file  = $inputFile
                    output_file = $outputFile
                }
            }
        }

        $problemManifest = [pscustomobject]@{
            id         = $problem.id
            slug       = "draft_{0:d2}" -f $problem.id
            title      = $problem.title
            full_score = $problem.full_score
            draft      = $true
            cases      = $caseManifest
        }

        $problemStatement | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $problemDir "problem.json") -Encoding UTF8 -NoNewline
        $problemManifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $problemDir "manifest.json") -Encoding UTF8 -NoNewline
        $rootManifest += $problemManifest
    }

    [pscustomobject]@{
        name     = $PackageTitle
        draft    = $true
        problems = $rootManifest
    } | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $ResolvedOutput "manifest.json") -Encoding UTF8 -NoNewline

    Write-Host "草稿题库已生成: $ResolvedOutput"
    Write-Host "题目数量: $(@($problems).Count)"
}

$resolvedSource = (Resolve-Path -LiteralPath $SourceDir).Path
$resolvedOutput = $OutputDir

if ($CleanOutput -and (Test-Path -LiteralPath $resolvedOutput)) {
    Remove-Item -LiteralPath $resolvedOutput -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $resolvedOutput | Out-Null
Build-Draft-Package -ResolvedSource $resolvedSource -ResolvedOutput $resolvedOutput -PackageTitle $PackageName

