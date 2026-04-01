param(
    [string]$ConfigPath = ".\config\model_provider.template.json",
    [switch]$StrictJson,
    [switch]$Mock
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$invokeScript = Join-Path $scriptRoot "invoke_llm_tasks.ps1"
$probeDir = Join-Path $scriptRoot ("_provider_probe_" + [DateTime]::Now.ToString("yyyyMMdd_HHmmss"))
$tasksDir = Join-Path $probeDir "tasks"
$outDir = Join-Path $probeDir "out"

try {
    New-Item -ItemType Directory -Force -Path $tasksDir | Out-Null

    $manifest = [pscustomobject]@{
        name  = "provider probe"
        tasks = @(
            [pscustomobject]@{
                id         = 1
                sourceFile = "probe.txt"
                title      = "provider-probe"
                promptFile = "task_01.prompt.txt"
                schemaFile = "llm_problem_schema.json"
            }
        )
    }

    $prompt = @"
请输出一个合法 JSON，严格符合下面结构，不要输出 markdown 代码块。

{
  "id": 1,
  "code": "PTEST",
  "title": "Provider Probe",
  "timeLimit": "1000ms",
  "memoryLimit": "256MB",
  "description": "返回固定结构用于测试 provider",
  "inputFormat": "无输入",
  "outputFormat": "输出固定文本",
  "notes": "",
  "samples": [
    {
      "title": "样例 1",
      "input": "",
      "output": "ok"
    }
  ],
  "cases": [
    {
      "name": "case01",
      "description": "固定输出",
      "points": 1,
      "input": "",
      "expected": "ok"
    }
  ],
  "draftWarnings": []
}
"@

    $schema = @"
{
  "type": "object",
  "required": ["id","code","title","timeLimit","memoryLimit","description","inputFormat","outputFormat","notes","samples","cases","draftWarnings"]
}
"@

    $manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $tasksDir "manifest.json") -Encoding UTF8 -NoNewline
    Set-Content -LiteralPath (Join-Path $tasksDir "task_01.prompt.txt") -Value $prompt -Encoding UTF8 -NoNewline
    Set-Content -LiteralPath (Join-Path $tasksDir "llm_problem_schema.json") -Value $schema -Encoding UTF8 -NoNewline

    & $invokeScript -TaskDir $tasksDir -OutputDir $outDir -ConfigPath $ConfigPath -Mock:$Mock

    $resultPath = Join-Path $outDir "problem_01.json"
    if (-not (Test-Path -LiteralPath $resultPath)) {
        throw "provider 自检失败：没有生成 problem_01.json"
    }

    $result = Get-Content -LiteralPath $resultPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($StrictJson) {
        if ([string]::IsNullOrWhiteSpace([string]$result.code) -or [string]::IsNullOrWhiteSpace([string]$result.title)) {
            throw "provider 自检失败：返回内容缺少 code 或 title"
        }
    }

    Write-Host "provider 自检通过"
    Write-Host "返回标题: $($result.title)"
    Write-Host "返回测试点数: $(@($result.cases).Count)"
}
finally {
    if (Test-Path -LiteralPath $probeDir) {
        Remove-Item -LiteralPath $probeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

