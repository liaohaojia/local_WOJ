Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$key = Read-Host "请输入 DeepSeek API Key"
if ([string]::IsNullOrWhiteSpace($key)) {
    throw "API Key 不能为空。"
}

[Environment]::SetEnvironmentVariable("DEEPSEEK_API_KEY", $key, "User")
Write-Host "已写入用户级环境变量 DEEPSEEK_API_KEY。"
Write-Host "重新打开终端后生效。"

