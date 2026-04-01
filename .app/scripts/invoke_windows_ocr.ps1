param(
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)]
    [string[]]$ImagePaths
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent (Resolve-Path -LiteralPath $MyInvocation.MyCommand.Path)
$sourcePath = Join-Path $scriptRoot 'windows_ocr_cli.cs'
$exePath = Join-Path $scriptRoot 'windows_ocr_cli.exe'
$cscPath = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\Roslyn\csc.exe'
$winMdPath = 'C:\Program Files (x86)\Windows Kits\10\UnionMetadata\10.0.26100.0\Windows.winmd'
$runtimePath = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\System.Runtime.dll'
$winRtRuntimePath = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\System.Runtime.WindowsRuntime.dll'

foreach ($path in @($cscPath, $winMdPath, $runtimePath, $winRtRuntimePath)) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "缺少编译依赖: $path"
    }
}

$needsBuild = (-not (Test-Path -LiteralPath $exePath)) -or ((Get-Item -LiteralPath $sourcePath).LastWriteTimeUtc -gt (Get-Item -LiteralPath $exePath).LastWriteTimeUtc)
if ($needsBuild) {
    & $cscPath /nologo /t:exe /out:$exePath /r:$winMdPath /r:$runtimePath /r:$winRtRuntimePath $sourcePath
    if ($LASTEXITCODE -ne 0) {
        throw "编译 windows_ocr_cli 失败。"
    }
}

$resolved = @(
    foreach ($path in $ImagePaths) {
        (Resolve-Path -LiteralPath $path).Path
    }
)

& $exePath @resolved
if ($LASTEXITCODE -ne 0) {
    throw "Windows OCR 执行失败。"
}
