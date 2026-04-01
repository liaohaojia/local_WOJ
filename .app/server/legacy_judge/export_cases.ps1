param(
    [string]$OutputRoot = (Join-Path (Split-Path $PSScriptRoot -Parent) "oj_data")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. "$PSScriptRoot\problem_bank.ps1"

$bank = Get-ProblemBank

New-Item -ItemType Directory -Path $OutputRoot -Force | Out-Null

$manifest = @()

foreach ($problem in $bank) {
    $problemDir = Join-Path $OutputRoot ("problem_{0:d2}" -f $problem.id)
    New-Item -ItemType Directory -Path $problemDir -Force | Out-Null

    foreach ($case in $problem.cases) {
        $inputPath = Join-Path $problemDir ($case.name + ".in")
        $outputPath = Join-Path $problemDir ($case.name + ".out")
        Set-Content -LiteralPath $inputPath -Value $case.input -Encoding UTF8 -NoNewline
        Set-Content -LiteralPath $outputPath -Value $case.expected -Encoding UTF8 -NoNewline
    }

    $problemMeta = [pscustomobject]@{
        id         = $problem.id
        slug       = $problem.slug
        title      = $problem.title
        full_score = $problem.full_score
        cases      = @(
            foreach ($case in $problem.cases) {
                [pscustomobject]@{
                    name        = $case.name
                    description = $case.description
                    points      = $case.points
                    input_file  = $case.name + ".in"
                    output_file = $case.name + ".out"
                }
            }
        )
    }

    $problemMeta | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $problemDir "manifest.json") -Encoding UTF8
    $manifest += $problemMeta
}

$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $OutputRoot "manifest.json") -Encoding UTF8

Write-Host "已导出测试数据到: $OutputRoot"
Write-Host "题目数量: $($bank.Count)"
Write-Host "总测试点: $((($bank | ForEach-Object { $_.cases.Count }) | Measure-Object -Sum).Sum)"


