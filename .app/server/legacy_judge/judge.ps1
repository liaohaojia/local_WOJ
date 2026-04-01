param(
    [Parameter(Mandatory = $true)]
    [int]$Problem,

    [string]$SourcePath,

    [string]$ExePath,

    [string]$Compiler = "auto",

    [int]$TimeLimitMs = 2000,

    [switch]$KeepBuildDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. "$PSScriptRoot\problem_bank.ps1"

function Resolve-ExistingPath {
    param([string]$PathValue)
    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        return $null
    }
    return (Resolve-Path -LiteralPath $PathValue).Path
}

function Get-CompilerCommand {
    param([string]$Preferred)

    if ($Preferred -ne "auto") {
        $cmd = Get-Command $Preferred -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
        throw "未找到指定编译器: $Preferred"
    }

    foreach ($name in @("g++.exe", "g++", "clang++.exe", "clang++", "cl.exe", "cl")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) {
            return $cmd.Source
        }
    }

    return $null
}

function Invoke-ProcessText {
    param(
        [string]$FilePath,
        [string]$Arguments,
        [string]$StandardInput = "",
        [int]$TimeoutMs = 2000
    )

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FilePath
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    $null = $process.Start()

    if ($null -ne $StandardInput) {
        $process.StandardInput.Write($StandardInput)
    }
    $process.StandardInput.Close()

    if (-not $process.WaitForExit($TimeoutMs)) {
        try { $process.Kill() } catch {}
        return [pscustomobject]@{
            TimedOut   = $true
            ExitCode   = $null
            StdOut     = ""
            StdErr     = "Time limit exceeded after ${TimeoutMs}ms."
        }
    }

    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()

    return [pscustomobject]@{
        TimedOut = $false
        ExitCode = $process.ExitCode
        StdOut   = $stdout
        StdErr   = $stderr
    }
}

function Compile-Source {
    param(
        [string]$CompilerPath,
        [string]$Source,
        [string]$OutExe,
        [string]$BuildDir
    )

    $compilerName = [System.IO.Path]::GetFileName($CompilerPath).ToLowerInvariant()

    if ($compilerName -like "g++*" -or $compilerName -like "clang++*") {
        $args = "`"$Source`" -O2 -std=c++17 -o `"$OutExe`""
        $result = Invoke-ProcessText -FilePath $CompilerPath -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) {
            throw "编译超时: $($result.StdErr)"
        }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) {
            throw "编译失败。`n$($result.StdErr)$($result.StdOut)"
        }
        return
    }

    if ($compilerName -like "cl*") {
        $args = "/nologo /EHsc /O2 /std:c++17 /Fe:`"$OutExe`" `"$Source`""
        $result = Invoke-ProcessText -FilePath $CompilerPath -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) {
            throw "编译超时: $($result.StdErr)"
        }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) {
            throw "编译失败。`n$($result.StdErr)$($result.StdOut)"
        }
        return
    }

    throw "暂不支持的编译器: $CompilerPath"
}

$problemInfo = Get-ProblemById -Id $Problem
if (-not $problemInfo) {
    throw "题号不存在: $Problem。可用题号为 1 到 23。"
}

$resolvedExe = $null
$buildDir = $null

if (-not [string]::IsNullOrWhiteSpace($ExePath)) {
    $resolvedExe = Resolve-ExistingPath $ExePath
}
elseif (-not [string]::IsNullOrWhiteSpace($SourcePath)) {
    $resolvedSource = Resolve-ExistingPath $SourcePath
    $compilerPath = Get-CompilerCommand -Preferred $Compiler
    if (-not $compilerPath) {
        throw "没有找到可用的 C++ 编译器。请安装 g++/clang++，或使用 -ExePath 直接指定已编译好的程序。"
    }

    $buildDir = Join-Path $PSScriptRoot ("build_" + [DateTime]::Now.ToString("yyyyMMdd_HHmmss_fff"))
    New-Item -ItemType Directory -Path $buildDir -Force | Out-Null
    $resolvedExe = Join-Path $buildDir "solution.exe"
    Compile-Source -CompilerPath $compilerPath -Source $resolvedSource -OutExe $resolvedExe -BuildDir $buildDir
}
else {
    throw "请提供 -SourcePath 或 -ExePath。"
}

Write-Host "题目: [$($problemInfo.id)] $($problemInfo.title)"
Write-Host "测试点: $($problemInfo.cases.Count) 个，每个 1 分"
if ($SourcePath) {
    Write-Host "已编译源码: $SourcePath"
} else {
    Write-Host "直接运行程序: $ExePath"
}
Write-Host ""

$passed = 0
$results = @()

foreach ($case in $problemInfo.cases) {
    $run = Invoke-ProcessText -FilePath $resolvedExe -Arguments "" -StandardInput $case.input -TimeoutMs $TimeLimitMs
    $actual = Normalize-Output $run.StdOut
    $expected = Normalize-Output $case.expected
    $ok = (-not $run.TimedOut) -and ($run.ExitCode -eq 0) -and ($actual -eq $expected)

    if ($ok) {
        $passed += 1
    }

    $results += [pscustomobject]@{
        case        = $case.name
        passed      = $ok
        description = $case.description
        expected    = $expected
        actual      = $actual
        stderr      = ($run.StdErr.Trim())
        exit_code   = $run.ExitCode
        timed_out   = $run.TimedOut
    }
}

foreach ($item in $results) {
    $status = if ($item.passed) { "PASS" } else { "FAIL" }
    Write-Host ("[{0}] {1} - {2}" -f $status, $item.case, $item.description)
    if (-not $item.passed) {
        if ($item.timed_out) {
            Write-Host "  原因: 超时"
        } elseif ($item.exit_code -ne 0) {
            Write-Host "  原因: 运行返回码 $($item.exit_code)"
        } else {
            Write-Host "  期望: $($item.expected)"
            Write-Host "  实际: $($item.actual)"
        }
        if ($item.stderr) {
            Write-Host "  stderr: $($item.stderr)"
        }
    }
}

Write-Host ""
Write-Host ("总分: {0}/{1}" -f $passed, $problemInfo.full_score)

if ($buildDir -and -not $KeepBuildDir) {
    Remove-Item -LiteralPath $buildDir -Recurse -Force
}

