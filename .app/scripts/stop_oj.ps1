Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent (Resolve-Path -LiteralPath $MyInvocation.MyCommand.Path)
$root = Split-Path -Parent $scriptRoot
$stateFile = Join-Path $root ".oj_server.json"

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

if (-not (Test-Path $stateFile)) {
    Write-Host "没有找到正在运行的 OJ 服务。"
    return
}

$state = Get-Content -LiteralPath $stateFile -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
if ($state) {
    $proc = Get-Process -Id ([int]$state.pid) -ErrorAction SilentlyContinue
    if ($proc) {
        Stop-Process -Id $proc.Id -Force
        Write-Host "OJ 服务已停止。"
    }
    else {
        Write-Host "状态文件存在，但进程已不在运行。"
    }

    $listeningPid = Get-ListeningPid -TargetPort ([int]$state.port)
    if ($listeningPid) {
        $listenerProc = Get-Process -Id $listeningPid -ErrorAction SilentlyContinue
        if ($listenerProc) {
            Stop-Process -Id $listenerProc.Id -Force
            Write-Host "已终止端口 $($state.port) 上的残留服务进程。"
        }
    }
}

Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue

