param(
    [int]$Port = 80,
    [switch]$OpenBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent (Resolve-Path -LiteralPath $MyInvocation.MyCommand.Path)
$root = Split-Path -Parent $scriptRoot
$stateFile = Join-Path $root ".oj_server.json"
$url = "http://127.0.0.1:$Port"
$serverScript = Join-Path $root 'server\oj_local_server.ps1'
$stdoutLog = Join-Path $root 'data\oj_server_stdout.log'
$stderrLog = Join-Path $root 'data\oj_server_stderr.log'

function Get-ListeningPid {
    param([int]$TargetPort)
    $lines = netstat -ano -p tcp | Select-String -Pattern (":$TargetPort\s+.*LISTENING\s+(\d+)$")
    foreach ($line in $lines) {
        if ($line.Matches.Count -gt 0) {
            return [int]$line.Matches[0].Groups[1].Value
        }
    }
    return $null
}

if (Test-Path $stateFile) {
    $state = Get-Content -LiteralPath $stateFile -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
    if ($state) {
        $proc = Get-Process -Id ([int]$state.pid) -ErrorAction SilentlyContinue
        if ($proc) {
            if ([int]$state.port -eq $Port -and (Get-ListeningPid -TargetPort $Port)) {
                Write-Host "OJ 服务已在运行: $url"
                if ($OpenBrowser) { Start-Process $url }
                return
            }
            Stop-Process -Id $proc.Id -Force
        }
    }
}

$listeningPid = Get-ListeningPid -TargetPort $Port
if ($listeningPid) {
    $existing = Get-Process -Id $listeningPid -ErrorAction SilentlyContinue
    if ($existing) { Stop-Process -Id $existing.Id -Force }
}

Remove-Item -LiteralPath $stdoutLog,$stderrLog -Force -ErrorAction SilentlyContinue
$proc = Start-Process -FilePath 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -ArgumentList '-ExecutionPolicy', 'Bypass', '-File', $serverScript, '-Port', "$Port" -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput $stdoutLog -RedirectStandardError $stderrLog -PassThru

@{ pid = $proc.Id; port = $Port } | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8 -NoNewline
for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Milliseconds 300
    if (Get-ListeningPid -TargetPort $Port) {
        Write-Host "OJ 服务已启动: $url"
        Write-Host "PID: $($proc.Id)"
        if ($OpenBrowser) { Start-Process $url }
        return
    }
    if (-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)) {
        break
    }
}

$stderr = if (Test-Path $stderrLog) { Get-Content -LiteralPath $stderrLog -Raw -ErrorAction SilentlyContinue } else { '' }
Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
throw ("OJ 服务启动失败。" + ($(if ($stderr) { "`n$stderr" } else { '' })))
if ($OpenBrowser) { Start-Process $url }


