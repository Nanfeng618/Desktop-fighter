$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godotConsoleExe = Join-Path $projectRoot ".tools\godot-4.7.1\Godot_v4.7.1-stable_win64_console.exe"

if (-not (Test-Path -LiteralPath $godotConsoleExe)) {
    throw "Godot 4.7.1 portable runtime was not found under .tools/godot-4.7.1."
}

$testScripts = @(
    "res://tests/display_layout_test.gd",
    "res://tests/fighter_controller_test.gd",
    "res://tests/fighter_dialogue_test.gd",
    "res://tests/combat_test.gd"
)

foreach ($testScript in $testScripts) {
    $logName = [System.IO.Path]::GetFileNameWithoutExtension($testScript) + ".log"
    $logPath = Join-Path $projectRoot ".godot\$logName"
    & $godotConsoleExe --headless --path $projectRoot --log-file $logPath --script $testScript
    $exitCode = $LASTEXITCODE
    $loggedFailures = @(
        Select-String -LiteralPath $logPath -Pattern "SCRIPT ERROR:|ERROR: FAIL:|tests failed" `
            -ErrorAction SilentlyContinue
    )
    if ($exitCode -ne 0 -or $loggedFailures.Count -gt 0) {
        throw "Gameplay test failed: $testScript (exit code $exitCode)."
    }
}
