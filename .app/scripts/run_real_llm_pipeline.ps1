param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$WorkspaceDir,

    [string]$PackageName = "真实模型流程题库",

    [string]$ConfigPath = ".\config\model_provider.template.json",

    [switch]$CleanWorkspace
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

& (Join-Path $scriptRoot "test_model_provider.ps1") -ConfigPath $ConfigPath -StrictJson

& (Join-Path $scriptRoot "run_raw_to_llm_package.ps1") `
    -SourceDir $SourceDir `
    -WorkspaceDir $WorkspaceDir `
    -PackageName $PackageName `
    -ConfigPath $ConfigPath `
    -CleanWorkspace:$CleanWorkspace


