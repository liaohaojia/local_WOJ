param(
    [Parameter(Mandatory = $true)]
    [int]$Problem,
    [Parameter(Mandatory = $true)]
    [string]$Language,
    [Parameter(Mandatory = $true)]
    [string]$SourcePath,
    [int]$TimeLimitMs = 2000,
    [switch]$JsonOutput,
    [string]$OutputPath,
    [string]$PackageJsonPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not $PackageJsonPath) {
    . "$PSScriptRoot\legacy_judge\problem_bank.ps1"
}

function Normalize-Output {
    param([string]$Text)
    if ($null -eq $Text) { return "" }
    return ([regex]::Replace($Text, "\s+", " ")).Trim()
}

function Resolve-ExistingPath {
    param([string]$PathValue)
    return (Resolve-Path -LiteralPath $PathValue).Path
}

function Invoke-ProcessText {
    param(
        [string]$FilePath,
        [string]$Arguments,
        [string]$StandardInput = "",
        [int]$TimeoutMs = 2000,
        [string]$WorkingDirectory = ""
    )
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FilePath
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
        $psi.WorkingDirectory = $WorkingDirectory
    }
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    $null = $process.Start()
    if ($null -ne $StandardInput) { $process.StandardInput.Write($StandardInput) }
    $process.StandardInput.Close()
    if (-not $process.WaitForExit($TimeoutMs)) {
        $stopwatch.Stop()
        try { $process.Kill() } catch {}
        return [pscustomobject]@{
            TimedOut      = $true
            ExitCode      = $null
            StdOut        = ""
            StdErr        = "Time limit exceeded after ${TimeoutMs}ms."
            WallTimeMs    = [int][Math]::Round($stopwatch.Elapsed.TotalMilliseconds)
            CpuTimeMs     = 0
            PeakMemoryKB  = 0
        }
    }
    $stopwatch.Stop()
    $cpuMs = 0
    $peakKb = 0
    try { $cpuMs = [int][Math]::Round($process.TotalProcessorTime.TotalMilliseconds) } catch {}
    try { $peakKb = [int][Math]::Round($process.PeakWorkingSet64 / 1KB) } catch {}
    return [pscustomobject]@{
        TimedOut      = $false
        ExitCode      = $process.ExitCode
        StdOut        = $process.StandardOutput.ReadToEnd()
        StdErr        = $process.StandardError.ReadToEnd()
        WallTimeMs    = [int][Math]::Round($stopwatch.Elapsed.TotalMilliseconds)
        CpuTimeMs     = $cpuMs
        PeakMemoryKB  = $peakKb
    }
}

function Get-CompilerSpec {
    $cl = Get-Command cl.exe -ErrorAction SilentlyContinue
    if (-not $cl) { $cl = Get-Command cl -ErrorAction SilentlyContinue }
    if ($cl) {
        return [pscustomobject]@{ kind = 'msvc-ready'; path = $cl.Source }
    }

    $gpp = Get-Command g++.exe -ErrorAction SilentlyContinue
    if (-not $gpp) { $gpp = Get-Command g++ -ErrorAction SilentlyContinue }
    if ($gpp) {
        return [pscustomobject]@{ kind = 'g++'; path = $gpp.Source }
    }

    $vcvarsCandidates = @(
        'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat',
        'C:\Program Files (x86)\Microsoft Visual Studio\2017\Community\VC\Auxiliary\Build\vcvars64.bat'
    )
    foreach ($candidate in $vcvarsCandidates) {
        if (Test-Path -LiteralPath $candidate) {
            return [pscustomobject]@{ kind = 'msvc-script'; vcvars = $candidate }
        }
    }

    throw '没有找到可用的 C++ 编译环境。'
}

function Compile-Source {
    param([pscustomobject]$CompilerSpec,[string]$Source,[string]$OutExe)
    $outDir = Split-Path -Parent $OutExe

    if ($CompilerSpec.kind -eq 'g++') {
        $args = "`"$Source`" -O2 -std=c++17 -o `"$OutExe`""
        $result = Invoke-ProcessText -FilePath $CompilerSpec.path -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        return ""
    }

    if ($CompilerSpec.kind -eq 'msvc-ready') {
        $args = "/nologo /EHsc /O2 /std:c++17 /Fo:`"$outDir\\`" /Fe:`"$OutExe`" `"$Source`""
        $result = Invoke-ProcessText -FilePath $CompilerSpec.path -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        $lines = (($result.StdOut + "`n" + $result.StdErr) -split "\r?\n") | Where-Object { $_ -match 'warning|error|fatal' }
        return (($lines -join "`n").Trim())
    }

    if ($CompilerSpec.kind -eq 'msvc-script') {
        $cmdLine = 'call "' + $CompilerSpec.vcvars + '" && cl /nologo /EHsc /O2 /std:c++17 /Fo:"' + $outDir + '\\" /Fe:"' + $OutExe + '" "' + $Source + '"'
        $result = Invoke-ProcessText -FilePath 'cmd.exe' -Arguments ('/c ' + $cmdLine) -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        $lines = (($result.StdOut + "`n" + $result.StdErr) -split "\r?\n") | Where-Object { $_ -match 'warning|error|fatal' }
        return (($lines -join "`n").Trim())
    }

    throw '不支持的编译器类型。'
}

function Get-CommandPath {
    param([string[]]$Names)
    foreach ($name in $Names) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    return $null
}

function Get-CCompilerSpec {
    $cl = Get-CommandPath -Names @('cl.exe', 'cl')
    if ($cl) {
        return [pscustomobject]@{ kind = 'msvc-ready'; path = $cl }
    }

    $gcc = Get-CommandPath -Names @('gcc.exe', 'gcc', 'clang.exe', 'clang')
    if ($gcc) {
        return [pscustomobject]@{ kind = 'gcc'; path = $gcc }
    }

    $vcvarsCandidates = @(
        'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat',
        'C:\Program Files (x86)\Microsoft Visual Studio\2017\Community\VC\Auxiliary\Build\vcvars64.bat'
    )
    foreach ($candidate in $vcvarsCandidates) {
        if (Test-Path -LiteralPath $candidate) {
            return [pscustomobject]@{ kind = 'msvc-script-c'; vcvars = $candidate }
        }
    }

    throw '没有找到可用的 C 编译环境。'
}

function Get-JavaToolchainSpec {
    $installedDirs = @(
        'C:\Program Files\Microsoft\jdk-21.0.10.7-hotspot'
    )

    foreach ($dir in $installedDirs) {
        $javaExe = Join-Path $dir 'bin\java.exe'
        $javacExe = Join-Path $dir 'bin\javac.exe'
        if ((Test-Path -LiteralPath $javaExe) -and (Test-Path -LiteralPath $javacExe)) {
            return [pscustomobject]@{
                javac = $javacExe
                java = $javaExe
            }
        }
    }

    $javac = Get-CommandPath -Names @('javac.exe', 'javac')
    $java = Get-CommandPath -Names @('java.exe', 'java')
    if (-not $javac -or -not $java) {
        throw '没有找到可用的 Java 运行环境（需要同时存在 javac 和 java）。'
    }
    return [pscustomobject]@{
        javac = $javac
        java = $java
    }
}

function Get-PythonToolchainSpec {
    $installedDirs = @(
        'C:\Users\lenovo\AppData\Local\Programs\Python\Python313',
        'C:\Users\lenovo\AppData\Local\Programs\Python\Python311'
    )

    foreach ($dir in $installedDirs) {
        $pythonExe = Join-Path $dir 'python.exe'
        if (-not (Test-Path -LiteralPath $pythonExe)) { continue }

        $probe = Invoke-ProcessText -FilePath $pythonExe -Arguments '-V' -TimeoutMs 5000
        if (-not $probe.TimedOut -and $probe.ExitCode -eq 0) {
            return [pscustomobject]@{
                path = $pythonExe
                prefixArgs = ''
            }
        }
    }

    $candidates = @(
        [pscustomobject]@{ name = 'python.exe'; prefixArgs = '' },
        [pscustomobject]@{ name = 'python'; prefixArgs = '' },
        [pscustomobject]@{ name = 'py.exe'; prefixArgs = '-3 ' },
        [pscustomobject]@{ name = 'py'; prefixArgs = '-3 ' }
    )

    foreach ($candidate in $candidates) {
        $path = Get-CommandPath -Names @($candidate.name)
        if (-not $path) { continue }

        $probe = Invoke-ProcessText -FilePath $path -Arguments ($candidate.prefixArgs + '-V') -TimeoutMs 5000
        if (-not $probe.TimedOut -and $probe.ExitCode -eq 0) {
            return [pscustomobject]@{
                path = $path
                prefixArgs = $candidate.prefixArgs
            }
        }
    }

    throw '没有找到可用的 Python 运行环境。'
}

function Compile-CSource {
    param([pscustomobject]$CompilerSpec,[string]$Source,[string]$OutExe)
    $outDir = Split-Path -Parent $OutExe

    if ($CompilerSpec.kind -eq 'gcc') {
        $args = "`"$Source`" -O2 -std=c11 -o `"$OutExe`""
        $result = Invoke-ProcessText -FilePath $CompilerSpec.path -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        return ""
    }

    if ($CompilerSpec.kind -eq 'msvc-ready') {
        $args = "/nologo /TC /O2 /Fo:`"$outDir\\`" /Fe:`"$OutExe`" `"$Source`""
        $result = Invoke-ProcessText -FilePath $CompilerSpec.path -Arguments $args -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        $lines = (($result.StdOut + "`n" + $result.StdErr) -split "\r?\n") | Where-Object { $_ -match 'warning|error|fatal' }
        return (($lines -join "`n").Trim())
    }

    if ($CompilerSpec.kind -eq 'msvc-script-c') {
        $cmdLine = 'call "' + $CompilerSpec.vcvars + '" && cl /nologo /TC /O2 /Fo:"' + $outDir + '\\" /Fe:"' + $OutExe + '" "' + $Source + '"'
        $result = Invoke-ProcessText -FilePath 'cmd.exe' -Arguments ('/c ' + $cmdLine) -TimeoutMs 30000
        if ($result.TimedOut) { throw '编译超时。' }
        if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $OutExe)) { throw ("编译失败。`n" + $result.StdErr + $result.StdOut) }
        $lines = (($result.StdOut + "`n" + $result.StdErr) -split "\r?\n") | Where-Object { $_ -match 'warning|error|fatal' }
        return (($lines -join "`n").Trim())
    }

    throw '不支持的 C 编译器类型。'
}

function Compile-JavaSource {
    param([pscustomobject]$Toolchain,[string]$Source,[string]$BuildDir)
    $args = '-encoding UTF-8 -d "' + $BuildDir + '" "' + $Source + '"'
    $result = Invoke-ProcessText -FilePath $Toolchain.javac -Arguments $args -TimeoutMs 30000
    if ($result.TimedOut) { throw '编译超时。' }
    if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $BuildDir 'Main.class'))) {
        throw ("编译失败。`n" + $result.StdErr + $result.StdOut)
    }
    return (($result.StdOut + "`n" + $result.StdErr).Trim())
}

function Check-PythonSource {
    param([pscustomobject]$Toolchain,[string]$Source,[string]$WorkingDirectory)
    $escapedSource = $Source.Replace('\', '\\').Replace("'", "\'")
    $args = $Toolchain.prefixArgs + "-X utf8 -c ""source = open(r'$escapedSource', 'r', encoding='utf-8-sig').read(); compile(source, r'$escapedSource', 'exec')"""
    $result = Invoke-ProcessText -FilePath $Toolchain.path -Arguments $args -TimeoutMs 30000 -WorkingDirectory $WorkingDirectory
    if ($result.TimedOut) { throw '语法检查超时。' }
    if ($result.ExitCode -ne 0) {
        throw ("语法检查失败。`n" + $result.StdErr + $result.StdOut)
    }
    return (($result.StdOut + "`n" + $result.StdErr).Trim())
}

function Remove-Utf8BomFromFile {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) {
        [System.IO.File]::WriteAllBytes($Path, $bytes[3..($bytes.Length - 1)])
    }
}

function Get-ExecutionPlan {
    param([string]$JudgeLanguage,[string]$ResolvedSource,[string]$BuildDir)
    switch ($JudgeLanguage) {
        'c' {
            $exePath = Join-Path $BuildDir 'solution.exe'
            $compilerSpec = Get-CCompilerSpec
            $compileLog = Compile-CSource -CompilerSpec $compilerSpec -Source $ResolvedSource -OutExe $exePath
            return [pscustomobject]@{
                compileLog = $compileLog
                runFile = $exePath
                runArguments = ''
                runWorkingDirectory = $BuildDir
            }
        }
        'cpp' {
            $exePath = Join-Path $BuildDir 'solution.exe'
            $compilerSpec = Get-CompilerSpec
            $compileLog = Compile-Source -CompilerSpec $compilerSpec -Source $ResolvedSource -OutExe $exePath
            return [pscustomobject]@{
                compileLog = $compileLog
                runFile = $exePath
                runArguments = ''
                runWorkingDirectory = $BuildDir
            }
        }
        'java' {
            Remove-Utf8BomFromFile -Path $ResolvedSource
            $toolchain = Get-JavaToolchainSpec
            $compileLog = Compile-JavaSource -Toolchain $toolchain -Source $ResolvedSource -BuildDir $BuildDir
            return [pscustomobject]@{
                compileLog = $compileLog
                runFile = $toolchain.java
                runArguments = '-cp "' + $BuildDir + '" Main'
                runWorkingDirectory = $BuildDir
            }
        }
        'python' {
            $toolchain = Get-PythonToolchainSpec
            $compileLog = Check-PythonSource -Toolchain $toolchain -Source $ResolvedSource -WorkingDirectory $BuildDir
            return [pscustomobject]@{
                compileLog = $compileLog
                runFile = $toolchain.path
                runArguments = $toolchain.prefixArgs + '-X utf8 "' + $ResolvedSource + '"'
                runWorkingDirectory = $BuildDir
            }
        }
        default {
            throw "不支持的语言: $JudgeLanguage"
        }
    }
}

function New-JsonResult {
    param([bool]$Ok,[int]$Score,[int]$TotalScore,[string]$Headline,[string]$CompilerMessage,[object]$Summary,[object[]]$Tests)
    return [pscustomobject]@{
        ok = $Ok
        mode = 'real'
        compiled = $Ok
        score = $Score
        totalScore = $TotalScore
        lastSubmitTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        headline = $Headline
        compilerMessage = $CompilerMessage
        summary = $Summary
        tests = $Tests
    }
}

if ($PackageJsonPath) { $problemInfo = Get-Content -LiteralPath $PackageJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json }
else { $problemInfo = Get-ProblemById -Id $Problem }
if (-not $problemInfo) { throw "题号不存在: $Problem。" }

$judgeLanguage = ([string]$Language).ToLowerInvariant()
$resolvedSource = Resolve-ExistingPath $SourcePath
$buildDir = Join-Path $PSScriptRoot ('build_' + [DateTime]::Now.ToString('yyyyMMdd_HHmmss_fff'))
$compileLog = ''

try {
    New-Item -ItemType Directory -Path $buildDir -Force | Out-Null
    $executionPlan = Get-ExecutionPlan -JudgeLanguage $judgeLanguage -ResolvedSource $resolvedSource -BuildDir $buildDir
    $compileLog = [string]$executionPlan.compileLog

    $passed = 0
    $results = @()
    $totalWallMs = 0
    $totalCpuMs = 0
    $totalPeakKb = 0
    $caseCount = @($problemInfo.cases).Count

    foreach ($case in @($problemInfo.cases)) {
        $run = Invoke-ProcessText -FilePath ([string]$executionPlan.runFile) -Arguments ([string]$executionPlan.runArguments) -StandardInput ([string]$case.input) -TimeoutMs $TimeLimitMs -WorkingDirectory ([string]$executionPlan.runWorkingDirectory)
        $actual = Normalize-Output $run.StdOut
        $expected = Normalize-Output ([string]$case.expected)
        $actualRaw = (($run.StdOut -replace "`r`n", "`n").TrimEnd())
        $expectedRaw = ((([string]$case.expected) -replace "`r`n", "`n").TrimEnd())
        $rawMatch = $actualRaw -eq $expectedRaw
        $normalizedMatch = $actual -eq $expected
        $ok = (-not $run.TimedOut) -and ($run.ExitCode -eq 0) -and $normalizedMatch
        if ($ok) { $passed += 1 }
        $totalWallMs += [int]$run.WallTimeMs
        $totalCpuMs += [int]$run.CpuTimeMs
        $totalPeakKb += [int]$run.PeakMemoryKB
        $reason = if ($ok) { if ($rawMatch) { '完全正确' } else { '输出正确（空白差异已忽略）' } } elseif ($run.TimedOut) { '运行时间过长' } elseif ($run.ExitCode -ne 0) { '运行错误' } else { '输出错误' }
        $results += [pscustomobject]@{
            name        = $case.name
            description = $case.description
            result      = $reason
            passed      = $ok
            stderr      = ($run.StdErr.Trim())
            exitCode    = $run.ExitCode
            timedOut    = $run.TimedOut
            wallTimeMs  = [int]$run.WallTimeMs
            cpuTimeMs   = [int]$run.CpuTimeMs
            peakMemoryKB = [int]$run.PeakMemoryKB
        }
    }

    $totalScore = [int]$problemInfo.full_score
    $headline = if ($passed -eq $totalScore) { '完全通过' } else { "通过 $passed/$totalScore 个测试点" }
    $avgWall = if ($caseCount -gt 0) { [Math]::Round($totalWallMs / $caseCount, 2) } else { 0 }
    $avgCpu = if ($caseCount -gt 0) { [Math]::Round($totalCpuMs / $caseCount, 2) } else { 0 }
    $avgMem = if ($caseCount -gt 0) { [Math]::Round($totalPeakKb / $caseCount, 2) } else { 0 }
    $summary = [pscustomobject]@{
        tests  = $caseCount
        memory = ("{0} KB" -f $avgMem)
        cpu    = ("{0} ms" -f $avgCpu)
        wall   = ("{0} ms" -f $avgWall)
    }
    $compilerMessage = if ([string]::IsNullOrWhiteSpace($compileLog)) { '编译成功。' } else { $compileLog }
    $payload = New-JsonResult -Ok $true -Score $passed -TotalScore $totalScore -Headline $headline -CompilerMessage $compilerMessage -Summary $summary -Tests $results
}
catch {
    $payload = [pscustomobject]@{ ok=$false; mode='real'; compiled=$false; score=0; totalScore=if($problemInfo){$problemInfo.full_score}else{10}; lastSubmitTime=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); headline='编译错误'; compilerMessage=$_.Exception.Message; summary='真实判题模式编译失败。'; tests=@() }
}
finally {
    if (Test-Path -LiteralPath $buildDir) { Remove-Item -LiteralPath $buildDir -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($JsonOutput) {
    $json = $payload | ConvertTo-Json -Depth 8
    if ($OutputPath) { Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8 -NoNewline } else { $json }
} else {
    Write-Host "题目: [$($problemInfo.id)] $($problemInfo.title)"
    Write-Host "语言: $judgeLanguage"
    Write-Host "通过测试点: $($payload.score)/$($payload.totalScore)"
    Write-Host $payload.headline
    Write-Host $payload.compilerMessage
    foreach ($item in $payload.tests) { Write-Host ('{0} - {1}' -f $item.name, $item.result) }
}

