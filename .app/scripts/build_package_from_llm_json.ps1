param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [string]$PackageName = "LLM生成题库",

    [switch]$CleanOutput
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$resolvedSource = (Resolve-Path -LiteralPath $SourceDir).Path
$resolvedOutput = $OutputDir

if ($CleanOutput -and (Test-Path -LiteralPath $resolvedOutput)) {
    Remove-Item -LiteralPath $resolvedOutput -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $resolvedOutput | Out-Null

$jsonFiles = @(Get-ChildItem -LiteralPath $resolvedSource -File | Where-Object { $_.Extension -eq ".json" -and $_.Name -ne "manifest.json" -and $_.Name -ne "llm_problem_schema.json" } | Sort-Object Name)
if (@($jsonFiles).Count -eq 0) {
    throw "源目录中没有找到模型输出 JSON 文件。"
}

$rootManifest = @()

foreach ($jsonFile in $jsonFiles) {
    $problem = Get-Content -LiteralPath $jsonFile.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    $problemDir = Join-Path $resolvedOutput ("problem_{0:d2}" -f [int]$problem.id)
    New-Item -ItemType Directory -Force -Path $problemDir | Out-Null

    $manifestCases = @()
    foreach ($case in @($problem.cases)) {
        $inputFile = $case.name + ".in"
        $outputFile = $case.name + ".out"
        Set-Content -LiteralPath (Join-Path $problemDir $inputFile) -Value ([string]$case.input) -Encoding UTF8 -NoNewline
        Set-Content -LiteralPath (Join-Path $problemDir $outputFile) -Value ([string]$case.expected) -Encoding UTF8 -NoNewline

        $manifestCases += [pscustomobject]@{
            name        = $case.name
            description = $case.description
            points      = [int]$case.points
            input_file  = $inputFile
            output_file = $outputFile
        }
    }

    $statement = [pscustomobject]@{
        id            = [int]$problem.id
        code          = [string]$problem.code
        title         = [string]$problem.title
        timeLimit     = [string]$problem.timeLimit
        memoryLimit   = [string]$problem.memoryLimit
        description   = [string]$problem.description
        inputFormat   = [string]$problem.inputFormat
        outputFormat  = [string]$problem.outputFormat
        notes         = [string]$problem.notes
        samples       = @($problem.samples)
        draftWarnings = @($problem.draftWarnings)
    }

    $sumPoints = 0
    foreach ($manifestCase in @($manifestCases)) {
        $sumPoints += [int]$manifestCase.points
    }
    $problemManifest = [pscustomobject]@{
        id         = [int]$problem.id
        slug       = "llm_{0:d2}" -f [int]$problem.id
        title      = [string]$problem.title
        full_score = $sumPoints
        cases      = $manifestCases
    }

    $statement | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $problemDir "problem.json") -Encoding UTF8 -NoNewline
    $problemManifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $problemDir "manifest.json") -Encoding UTF8 -NoNewline
    $rootManifest += $problemManifest
}

[pscustomobject]@{
    name     = $PackageName
    problems = $rootManifest
} | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $resolvedOutput "manifest.json") -Encoding UTF8 -NoNewline

Write-Host "LLM 结果题库已生成: $resolvedOutput"
Write-Host "题目数量: $(@($rootManifest).Count)"



