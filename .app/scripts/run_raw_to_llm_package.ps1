param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$WorkspaceDir,

    [string]$PackageName = "LLM一键流程题库",

    [string]$ConfigPath = ".\config\model_provider.template.json",

    [switch]$Mock,

    [switch]$CleanWorkspace
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$tasksDir = Join-Path $WorkspaceDir "tasks"
$llmJsonDir = Join-Path $WorkspaceDir "llm_json"
$packageDir = Join-Path $WorkspaceDir "package"

if ($CleanWorkspace -and (Test-Path -LiteralPath $WorkspaceDir)) {
    Remove-Item -LiteralPath $WorkspaceDir -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $WorkspaceDir | Out-Null

& (Join-Path $scriptRoot "build_llm_tasks_from_raw.ps1") `
    -SourceDir $SourceDir `
    -OutputDir $tasksDir `
    -PackageName $PackageName

& (Join-Path $scriptRoot "invoke_llm_tasks.ps1") `
    -TaskDir $tasksDir `
    -OutputDir $llmJsonDir `
    -ConfigPath $ConfigPath `
    -Mock:$Mock

& (Join-Path $scriptRoot "build_package_from_llm_json.ps1") `
    -SourceDir $llmJsonDir `
    -OutputDir $packageDir `
    -PackageName $PackageName `
    -CleanOutput

Write-Host "一键流程完成"
Write-Host "任务目录: $tasksDir"
Write-Host "模型结果目录: $llmJsonDir"
Write-Host "题库包目录: $packageDir"

