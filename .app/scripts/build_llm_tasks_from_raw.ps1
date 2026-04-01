param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [string]$PackageName = "LLM转换任务"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Clean-Text {
    param([string]$Text)
    if ($null -eq $Text) { return "" }
    return (([string]$Text -replace '\r\n?', "`n").Trim())
}

function New-TaskPrompt {
    param(
        [int]$Id,
        [string]$Title,
        [string]$Body
    )

    return @"
你现在要把一道原始题面转换成标准 OJ 结构化数据。

要求：
1. 保留原题语义，不要改题意。
2. 输出必须是合法 JSON，不要加 markdown 代码块。
3. 如果无法确定信息，请在 draftWarnings 中说明，不要编造。
4. 尽量补全：
   - code
   - title
   - description
   - inputFormat
   - outputFormat
   - notes
   - samples
   - cases
5. cases 中每个测试点必须包含：
   - name
   - description
   - points
   - input
   - expected

JSON 目标结构：
{
  "id": $Id,
  "code": "P0001",
  "title": "题目名",
  "timeLimit": "1000ms",
  "memoryLimit": "256MB",
  "description": "题目描述",
  "inputFormat": "输入格式",
  "outputFormat": "输出格式",
  "notes": "补充说明",
  "samples": [
    {
      "title": "样例 1",
      "input": "输入",
      "output": "输出"
    }
  ],
  "cases": [
    {
      "name": "case01",
      "description": "测试点说明",
      "points": 1,
      "input": "测试输入",
      "expected": "期望输出"
    }
  ],
  "draftWarnings": [
    "若有不确定信息，在这里说明"
  ]
}

原始文件标题：
$Title

原始题面：
$Body
"@
}

$resolvedSource = (Resolve-Path -LiteralPath $SourceDir).Path
$resolvedOutput = $OutputDir

New-Item -ItemType Directory -Force -Path $resolvedOutput | Out-Null

$files = @(Get-ChildItem -LiteralPath $resolvedSource -File | Where-Object { $_.Extension -in @(".md", ".txt") } | Sort-Object Name)
if (@($files).Count -eq 0) {
    throw "源目录中没有找到 .md 或 .txt 文件。"
}

$tasks = @()
$index = 1

foreach ($file in $files) {
    $raw = Clean-Text (Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8)
    $title = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    $task = [pscustomobject]@{
        id         = $index
        sourceFile = $file.Name
        title      = $title
        promptFile = ("task_{0:d2}.prompt.txt" -f $index)
        schemaFile = "llm_problem_schema.json"
    }
    $tasks += $task

    $prompt = New-TaskPrompt -Id $index -Title $title -Body $raw
    Set-Content -LiteralPath (Join-Path $resolvedOutput $task.promptFile) -Value $prompt -Encoding UTF8 -NoNewline
    $index += 1
}

$manifest = [pscustomobject]@{
    name  = $PackageName
    tasks = $tasks
}

$schema = @'
{
  "type": "object",
  "required": [
    "id",
    "code",
    "title",
    "timeLimit",
    "memoryLimit",
    "description",
    "inputFormat",
    "outputFormat",
    "notes",
    "samples",
    "cases",
    "draftWarnings"
  ],
  "properties": {
    "id": { "type": "integer" },
    "code": { "type": "string" },
    "title": { "type": "string" },
    "timeLimit": { "type": "string" },
    "memoryLimit": { "type": "string" },
    "description": { "type": "string" },
    "inputFormat": { "type": "string" },
    "outputFormat": { "type": "string" },
    "notes": { "type": "string" },
    "samples": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["title", "input", "output"],
        "properties": {
          "title": { "type": "string" },
          "input": { "type": "string" },
          "output": { "type": "string" }
        }
      }
    },
    "cases": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["name", "description", "points", "input", "expected"],
        "properties": {
          "name": { "type": "string" },
          "description": { "type": "string" },
          "points": { "type": "integer" },
          "input": { "type": "string" },
          "expected": { "type": "string" }
        }
      }
    },
    "draftWarnings": {
      "type": "array",
      "items": { "type": "string" }
    }
  }
}
'@

$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $resolvedOutput "manifest.json") -Encoding UTF8 -NoNewline
Set-Content -LiteralPath (Join-Path $resolvedOutput "llm_problem_schema.json") -Value $schema -Encoding UTF8 -NoNewline

Write-Host "LLM 任务已生成: $resolvedOutput"
Write-Host "任务数量: $(@($tasks).Count)"

