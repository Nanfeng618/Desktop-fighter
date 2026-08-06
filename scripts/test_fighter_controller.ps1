$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godotConsoleExe = Join-Path $projectRoot ".tools\godot-4.7.1\Godot_v4.7.1-stable_win64_console.exe"
$logPath = Join-Path $projectRoot ".godot\fighter-tests.log"

if (-not (Test-Path -LiteralPath $godotConsoleExe)) {
    throw "Godot 4.7.1 portable runtime was not found under .tools/godot-4.7.1."
}

& $godotConsoleExe --headless --path $projectRoot --log-file $logPath `
    --script res://tests/fighter_controller_test.gd
$exitCode = $LASTEXITCODE
$loggedFailures = @(
    Select-String -LiteralPath $logPath -Pattern "SCRIPT ERROR:|ERROR: FAIL:|tests failed" `
        -ErrorAction SilentlyContinue
)
if ($exitCode -ne 0 -or $loggedFailures.Count -gt 0) {
    throw "Fighter controller tests failed (exit code $exitCode)."
}
