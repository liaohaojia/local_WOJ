param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [Parameter(Mandatory = $true)]
    [string]$WorkspaceDir,

    [string]$PackageName = "DeepSeek Reasoner 自动转换题库",

    [switch]$CleanWorkspace
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path (Split-Path -Parent $scriptRoot) "config\model_provider.deepseek_reasoner.ready.json"

& (Join-Path $scriptRoot "run_real_llm_pipeline.ps1") `
  -SourceDir $SourceDir `
  -WorkspaceDir $WorkspaceDir `
  -PackageName $PackageName `
  -ConfigPath $configPath `
  -CleanWorkspace:$CleanWorkspace

