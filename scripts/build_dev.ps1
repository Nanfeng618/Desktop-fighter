$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godotExe = Join-Path $projectRoot ".tools\godot-4.7.1\Godot_v4.7.1-stable_win64.exe"
$godotConsoleExe = Join-Path $projectRoot ".tools\godot-4.7.1\Godot_v4.7.1-stable_win64_console.exe"
$buildDirectory = Join-Path $projectRoot "builds\windows"
$packPath = Join-Path $buildDirectory "desktop-fighter.pck"
$runtimePath = Join-Path $buildDirectory "desktop-fighter.exe"
$helperSource = Join-Path $projectRoot "native\windows\WindowInputHelper.cs"
$helperPath = Join-Path $buildDirectory "WindowInputHelper.exe"
$csharpCompiler = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"

if (-not (Test-Path -LiteralPath $godotExe) -or -not (Test-Path -LiteralPath $godotConsoleExe)) {
    throw "Godot 4.7.1 portable runtime was not found under .tools/godot-4.7.1."
}

if (-not (Test-Path -LiteralPath $csharpCompiler)) {
    throw "The Windows C# compiler was not found at $csharpCompiler."
}

New-Item -ItemType Directory -Force -Path $buildDirectory | Out-Null

$runningBuild = Get-Process -Name "desktop-fighter" -ErrorAction SilentlyContinue
if ($runningBuild) {
    throw "desktop-fighter.exe is running. Exit it from the system tray before rebuilding."
}

& $godotConsoleExe --headless --path $projectRoot --export-pack "Windows Desktop" $packPath
if ($LASTEXITCODE -ne 0) {
    throw "Godot failed to export the project pack (exit code $LASTEXITCODE)."
}

Copy-Item -LiteralPath $godotExe -Destination $runtimePath -Force

& $csharpCompiler /nologo /target:exe /platform:x64 /optimize+ /out:$helperPath $helperSource
if ($LASTEXITCODE -ne 0) {
    throw "Failed to compile WindowInputHelper.exe (exit code $LASTEXITCODE)."
}

Write-Host "Development build created:"
Write-Host "  $runtimePath"
Write-Host "  $packPath"
Write-Host "  $helperPath"
