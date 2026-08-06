$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$buildDirectory = Join-Path $projectRoot "builds\windows"
$gamePath = Join-Path $buildDirectory "desktop-fighter.exe"
$probeSource = Join-Path $projectRoot "native\windows\ClickThroughProbe.cs"
$probePath = Join-Path ([System.IO.Path]::GetTempPath()) "DesktopFighterClickThroughProbe.exe"
$csharpCompiler = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"

if (Get-Process -Name "desktop-fighter" -ErrorAction SilentlyContinue) {
    throw "desktop-fighter.exe is already running. Exit it before running this test."
}

& $csharpCompiler /nologo /target:exe /out:$probePath `
    /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $probeSource
if ($LASTEXITCODE -ne 0) {
    throw "Failed to compile the click-through probe."
}

$game = $null
try {
    $game = Start-Process -FilePath $gamePath -WorkingDirectory $buildDirectory -PassThru
    Start-Sleep -Milliseconds 1500
    & $probePath
    $probeExitCode = $LASTEXITCODE
    if ($probeExitCode -ne 0) {
        throw "Click-through regression test failed (exit code $probeExitCode)."
    }
    Write-Host "Click-through regression test passed."
} finally {
    if ($game -and -not $game.HasExited) {
        Stop-Process -Id $game.Id -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $probePath) {
        Remove-Item -LiteralPath $probePath -Force
    }
}
