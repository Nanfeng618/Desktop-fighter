$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godotVersion = "4.7.1"
$godotDirectory = Join-Path $projectRoot ".tools\godot-$godotVersion"
$godotExe = Join-Path $godotDirectory "Godot_v4.7.1-stable_win64.exe"
$godotConsoleExe = Join-Path $godotDirectory "Godot_v4.7.1-stable_win64_console.exe"
$buildDirectory = Join-Path $projectRoot "builds\windows"
$packPath = Join-Path $buildDirectory "desktop-fighter.pck"
$runtimePath = Join-Path $buildDirectory "desktop-fighter.exe"
$helperSource = Join-Path $projectRoot "native\windows\WindowInputHelper.cs"
$helperPath = Join-Path $buildDirectory "WindowInputHelper.exe"
$csharpCompiler = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"

if (-not (Test-Path -LiteralPath $godotExe) -or -not (Test-Path -LiteralPath $godotConsoleExe)) {
    $downloadUrl = "https://github.com/godotengine/godot/releases/download/$godotVersion-stable/Godot_v$godotVersion-stable_win64.exe.zip"
    $archivePath = Join-Path $projectRoot ".tools\Godot_v$godotVersion-stable_win64.exe.zip"

    Write-Host "Downloading Godot $godotVersion (first run only)..."
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $archivePath) | Out-Null
    Invoke-WebRequest -Uri $downloadUrl -OutFile $archivePath

    Write-Host "Preparing Godot..."
    New-Item -ItemType Directory -Force -Path $godotDirectory | Out-Null
    Expand-Archive -LiteralPath $archivePath -DestinationPath $godotDirectory -Force
    Remove-Item -LiteralPath $archivePath -Force
}

if (-not (Test-Path -LiteralPath $godotExe) -or -not (Test-Path -LiteralPath $godotConsoleExe)) {
    throw "Godot $godotVersion could not be prepared under .tools/godot-$godotVersion."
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