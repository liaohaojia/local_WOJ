param(
    [Parameter(Mandatory = $true)]
    [string]$TaskDir,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [string]$ConfigPath = ".\config\model_provider.template.json",

    [switch]$Mock,

    [switch]$CleanOutput,

    [int]$MaxAttempts = 3
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Read-JsonFile {
    param([string]$Path)
    return (Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Get-EnvOrEmpty {
    param([string]$Name)
    $value = [Environment]::GetEnvironmentVariable($Name)
    if ($null -eq $value) { return "" }
    return [string]$value
}

function Invoke-OpenAICompatibleChat {
    param([pscustomobject]$Config,[string]$Prompt)
    $headers = @{}
    if ($Config.headers) {
        foreach ($pair in $Config.headers.PSObject.Properties) {
            $headers[$pair.Name] = [string]$pair.Value
        }
    }
    if ($Config.apiKeyEnv) {
        $apiKey = Get-EnvOrEmpty -Name ([string]$Config.apiKeyEnv)
        if ([string]::IsNullOrWhiteSpace($apiKey)) {
            throw "没有找到环境变量 $($Config.apiKeyEnv)。"
        }
        $headers["Authorization"] = "Bearer $apiKey"
    }
    if (-not $headers.ContainsKey("Content-Type")) {
        $headers["Content-Type"] = "application/json"
    }
    $systemPrompt = if (($Config.PSObject.Properties.Name -contains 'systemPromptFile') -and $Config.systemPromptFile) {
        $path = Resolve-Path -LiteralPath ([string]$Config.systemPromptFile) -ErrorAction SilentlyContinue
        if (-not $path) {
            $path = Resolve-Path -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) ([string]$Config.systemPromptFile)) -ErrorAction SilentlyContinue
        }
        if (-not $path) {
            throw "找不到 systemPromptFile: $($Config.systemPromptFile)"
        }
        Get-Content -LiteralPath $path -Raw -Encoding UTF8
    }
    else {
        [string]$Config.systemPrompt
    }

    $body = [pscustomobject]@{
        model       = [string]$Config.model
        temperature = [double]$Config.temperature
        max_tokens  = [int]$Config.max_tokens
        messages    = @(
            [pscustomobject]@{ role = "system"; content = $systemPrompt },
            [pscustomobject]@{ role = "user"; content = $Prompt }
        )
    }
    $response = Invoke-RestMethod -Method Post -Uri ([string]$Config.endpoint) -Headers $headers -Body ($body | ConvertTo-Json -Depth 10)
    $content = $response.choices[0].message.content
    if (-not $content) { throw "模型没有返回有效内容。" }
    return [string]$content
}

function Invoke-OllamaChat {
    param([pscustomobject]$Config,[string]$Prompt)
    $systemPrompt = if (($Config.PSObject.Properties.Name -contains 'systemPromptFile') -and $Config.systemPromptFile) {
        $path = Resolve-Path -LiteralPath ([string]$Config.systemPromptFile) -ErrorAction SilentlyContinue
        if (-not $path) {
            $path = Resolve-Path -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) ([string]$Config.systemPromptFile)) -ErrorAction SilentlyContinue
        }
        if (-not $path) {
            throw "找不到 systemPromptFile: $($Config.systemPromptFile)"
        }
        Get-Content -LiteralPath $path -Raw -Encoding UTF8
    }
    else {
        [string]$Config.systemPrompt
    }

    $body = [pscustomobject]@{
        model   = [string]$Config.model
        stream  = $false
        format  = "json"
        options = [pscustomobject]@{ temperature = [double]$Config.temperature }
        messages = @(
            [pscustomobject]@{ role = "system"; content = $systemPrompt },
            [pscustomobject]@{ role = "user"; content = $Prompt }
        )
    }
    $response = Invoke-RestMethod -Method Post -Uri ([string]$Config.endpoint) -ContentType "application/json" -Body ($body | ConvertTo-Json -Depth 10)
    if (-not $response.message.content) { throw "Ollama 没有返回有效内容。" }
    return [string]$response.message.content
}

function Extract-JsonString {
    param([string]$Raw)
    $text = ([string]$Raw).Trim()
    $fenced = [regex]::Match($text, '(?s)```json\s*(\{.*\})\s*```')
    if ($fenced.Success) { return $fenced.Groups[1].Value.Trim() }
    $genericFenced = [regex]::Match($text, '(?s)```\s*(\{.*\})\s*```')
    if ($genericFenced.Success) { return $genericFenced.Groups[1].Value.Trim() }
    $first = $text.IndexOf('{')
    $last = $text.LastIndexOf('}')
    if ($first -ge 0 -and $last -gt $first) {
        return $text.Substring($first, $last - $first + 1).Trim()
    }
    throw "模型输出中没有找到 JSON 对象。"
}

function Validate-ProblemJson {
    param([pscustomobject]$Object)
    $required = @('id','code','title','timeLimit','memoryLimit','description','inputFormat','outputFormat','notes','samples','cases','draftWarnings')
    foreach ($field in $required) {
        if (-not ($Object.PSObject.Properties.Name -contains $field)) {
            throw "缺少字段: $field"
        }
    }
    foreach ($sample in @($Object.samples)) {
        foreach ($field in @('title','input','output')) {
            if (-not ($sample.PSObject.Properties.Name -contains $field)) {
                throw "sample 缺少字段: $field"
            }
        }
    }
    foreach ($case in @($Object.cases)) {
        foreach ($field in @('name','description','points','input','expected')) {
            if (-not ($case.PSObject.Properties.Name -contains $field)) {
                throw "case 缺少字段: $field"
            }
        }
    }
}

function Normalize-ProblemJson {
    param([pscustomobject]$Object)
    $Object.id = [int]$Object.id
    $Object.code = [string]$Object.code
    $Object.title = [string]$Object.title
    $Object.timeLimit = [string]$Object.timeLimit
    $Object.memoryLimit = [string]$Object.memoryLimit
    $Object.description = [string]$Object.description
    $Object.inputFormat = [string]$Object.inputFormat
    $Object.outputFormat = [string]$Object.outputFormat
    $Object.notes = [string]$Object.notes
    $Object.samples = @($Object.samples)
    $Object.cases = @($Object.cases)
    $Object.draftWarnings = @($Object.draftWarnings)
    foreach ($case in @($Object.cases)) {
        $case.name = [string]$case.name
        $case.description = [string]$case.description
        $case.points = [int]$case.points
        $case.input = [string]$case.input
        $case.expected = [string]$case.expected
    }
    return $Object
}

function Build-FixPrompt {
    param([string]$PreviousResponse,[string]$ErrorMessage)
    return @"
你上一次输出的 JSON 不符合要求。

错误：
$ErrorMessage

请严格修复，只输出合法 JSON，不要输出 markdown 代码块。

上一次输出：
$PreviousResponse
"@
}

function Invoke-ConfiguredModel {
    param([pscustomobject]$Config,[string]$Prompt)
    switch ([string]$Config.requestType) {
        'openai_compatible_chat' { return (Invoke-OpenAICompatibleChat -Config $Config -Prompt $Prompt) }
        'ollama_chat' { return (Invoke-OllamaChat -Config $Config -Prompt $Prompt) }
        default { throw "暂不支持的 requestType: $($Config.requestType)" }
    }
}

function Build-MockResult {
    param([int]$Id,[string]$Title)
    return [pscustomobject]@{
        id            = $Id
        code          = "DRAFT{0:d4}" -f $Id
        title         = $Title
        timeLimit     = "1000ms"
        memoryLimit   = "256MB"
        description   = "这是 mock 模式生成的占位题面，请用真实模型结果替换。"
        inputFormat   = "请根据原始题面补全输入格式。"
        outputFormat  = "请根据原始题面补全输出格式。"
        notes         = ""
        samples       = @()
        cases         = @()
        draftWarnings = @("当前为 mock 模式，没有真实调用模型。", "请根据 task prompt 手动或通过模型补全正式内容。")
    } | ConvertTo-Json -Depth 10
}

$resolvedTaskDir = (Resolve-Path -LiteralPath $TaskDir).Path
$resolvedOutputDir = $OutputDir
if ($CleanOutput -and (Test-Path -LiteralPath $resolvedOutputDir)) {
    Remove-Item -LiteralPath $resolvedOutputDir -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $resolvedOutputDir | Out-Null

$manifestPath = Join-Path $resolvedTaskDir 'manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw '没有找到任务清单 manifest.json。'
}
$manifest = Read-JsonFile -Path $manifestPath
$config = Read-JsonFile -Path (Resolve-Path -LiteralPath $ConfigPath)

foreach ($task in @($manifest.tasks)) {
    $promptPath = Join-Path $resolvedTaskDir ([string]$task.promptFile)
    $prompt = Get-Content -LiteralPath $promptPath -Raw -Encoding UTF8
    $outPath = Join-Path $resolvedOutputDir ('problem_{0:d2}.json' -f [int]$task.id)
    if ($Mock) {
        $resultJson = Build-MockResult -Id ([int]$task.id) -Title ([string]$task.title)
        Set-Content -LiteralPath $outPath -Value $resultJson -Encoding UTF8 -NoNewline
        continue
    }
    $attempt = 1
    $currentPrompt = $prompt
    $validated = $false
    while ($attempt -le $MaxAttempts -and -not $validated) {
        $rawResponse = Invoke-ConfiguredModel -Config $config -Prompt $currentPrompt
        try {
            $jsonText = Extract-JsonString -Raw $rawResponse
            $jsonObject = $jsonText | ConvertFrom-Json
            Validate-ProblemJson -Object $jsonObject
            $normalized = Normalize-ProblemJson -Object $jsonObject
            $normalized | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $outPath -Encoding UTF8 -NoNewline
            $validated = $true
        }
        catch {
            if ($attempt -ge $MaxAttempts) {
                throw "任务 $($task.id) 模型输出校验失败: $($_.Exception.Message)"
            }
            $currentPrompt = Build-FixPrompt -PreviousResponse $rawResponse -ErrorMessage $_.Exception.Message
            $attempt += 1
        }
    }
}

Write-Host "模型输出已生成: $resolvedOutputDir"
Write-Host "任务数量: $(@($manifest.tasks).Count)"



