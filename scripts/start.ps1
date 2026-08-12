$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$buildScript = Join-Path $PSScriptRoot "build_dev.ps1"
$runtimePath = Join-Path $projectRoot "builds\windows\desktop-fighter.exe"

& $buildScript

if (-not (Test-Path -LiteralPath $runtimePath)) {
    throw "Build completed without creating $runtimePath."
}

Write-Host "Starting the latest Desktop Fighter build..."
Start-Process -FilePath $runtimePath -WorkingDirectory (Split-Path -Parent $runtimePath)