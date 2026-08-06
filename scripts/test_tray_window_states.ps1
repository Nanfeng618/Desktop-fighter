param(
    [switch]$RapidReopen
)

$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$buildDirectory = Join-Path $projectRoot "builds\windows"
$gamePath = Join-Path $buildDirectory "desktop-fighter.exe"
$probeSource = Join-Path $projectRoot "native\windows\ClickThroughProbe.cs"
$probePath = Join-Path ([System.IO.Path]::GetTempPath()) "DesktopFighterTrayStateProbe.exe"
$csharpCompiler = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$controlMenuIndex = 0
$windowMenuIndex = 3
$capturePaths = [ordered]@{
    Before = Join-Path ([System.IO.Path]::GetTempPath()) "desktop-fighter-before-tray.png"
    MenuOpen = Join-Path ([System.IO.Path]::GetTempPath()) "desktop-fighter-menu-open.png"
    After50 = Join-Path ([System.IO.Path]::GetTempPath()) "desktop-fighter-menu-closed-50ms.png"
    After300 = Join-Path ([System.IO.Path]::GetTempPath()) "desktop-fighter-menu-closed-300ms.png"
    After1000 = Join-Path ([System.IO.Path]::GetTempPath()) "desktop-fighter-menu-closed-1000ms.png"
}

if (Get-Process -Name "desktop-fighter" -ErrorAction SilentlyContinue) {
    throw "desktop-fighter.exe is already running. Exit it before running this test."
}

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace DesktopFighterTrayTest -Name NativeMethods -MemberDefinition @'
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)]
public struct Rect
{
    public int Left;
    public int Top;
    public int Right;
    public int Bottom;
}

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, System.UIntPtr extraInfo);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern System.IntPtr GetForegroundWindow();

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool SetForegroundWindow(System.IntPtr window);

[System.Runtime.InteropServices.DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
public static extern System.IntPtr GetWindowLongPtr(System.IntPtr window, int index);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern void keybd_event(byte virtualKey, byte scanCode, uint flags, System.UIntPtr extraInfo);

[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern System.IntPtr FindWindow(string className, string windowName);

[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int GetClassName(System.IntPtr window, System.Text.StringBuilder text, int maxCount);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern System.IntPtr SendMessage(System.IntPtr window, uint message, System.IntPtr wParam, System.IntPtr lParam);

[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int GetMenuString(System.IntPtr menu, uint item, System.Text.StringBuilder text, int maxCount, uint flags);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool GetMenuItemRect(System.IntPtr window, System.IntPtr menu, uint item, out Rect rect);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool GetWindowRect(System.IntPtr window, out Rect rect);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool IsWindowVisible(System.IntPtr window);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool IsIconic(System.IntPtr window);

public delegate bool EnumWindowsProc(System.IntPtr window, System.IntPtr state);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool EnumWindows(EnumWindowsProc callback, System.IntPtr state);

[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern uint GetWindowThreadProcessId(System.IntPtr window, out uint processId);

public static System.IntPtr FindVisibleWindowForProcess(int targetProcessId)
{
    System.IntPtr result = System.IntPtr.Zero;
    EnumWindows(delegate(System.IntPtr window, System.IntPtr state)
    {
        uint processId;
        GetWindowThreadProcessId(window, out processId);
        if (processId == (uint)targetProcessId && IsWindowVisible(window))
        {
            result = window;
            return false;
        }
        return true;
    }, System.IntPtr.Zero);
    return result;
}
'@

function Get-TrayPoint {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $elements = $root.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition
    )
    for ($index = 0; $index -lt $elements.Count; $index++) {
        $element = $elements.Item($index)
        $rect = $element.Current.BoundingRectangle
        if (
            $element.Current.AutomationId -eq "NotifyItemIcon" -and
            $element.Current.Name -like "Desktop Fighter*" -and
            $rect.Width -gt 0 -and
            $rect.Height -gt 0
        ) {
            return [System.Drawing.Point]::new(
                [int]($rect.Left + $rect.Width / 2),
                [int]($rect.Top + $rect.Height / 2)
            )
        }
    }
    throw "Desktop Fighter tray icon was not found."
}

function Invoke-MouseButton([System.Drawing.Point]$point, [bool]$rightButton) {
    [System.Windows.Forms.Cursor]::Position = $point
    $down = 8
    $up = 16
    if (-not $rightButton) {
        $down = 2
        $up = 4
    }
    [DesktopFighterTrayTest.NativeMethods]::mouse_event($down, 0, 0, 0, [UIntPtr]::Zero)
    [DesktopFighterTrayTest.NativeMethods]::mouse_event($up, 0, 0, 0, [UIntPtr]::Zero)
}

function Open-TrayMenu([System.Drawing.Point]$trayPoint, [int]$settleMilliseconds = 300) {
    Invoke-MouseButton $trayPoint $true
    Start-Sleep -Milliseconds $settleMilliseconds
    $popupWindow = [IntPtr]::Zero
    for ($attempt = 0; $attempt -lt 20 -and $popupWindow -eq [IntPtr]::Zero; $attempt++) {
        $popupWindow = [DesktopFighterTrayTest.NativeMethods]::FindWindow("#32768", $null)
        if ($popupWindow -eq [IntPtr]::Zero) {
            Start-Sleep -Milliseconds 25
        }
    }
    if ($popupWindow -eq [IntPtr]::Zero) {
        $popupWindow = [DesktopFighterTrayTest.NativeMethods]::GetForegroundWindow()
    }
    $className = New-Object System.Text.StringBuilder 256
    [void][DesktopFighterTrayTest.NativeMethods]::GetClassName($popupWindow, $className, 256)
    if ($className.ToString() -ne "#32768") {
        throw "Expected a native popup menu, got '$($className.ToString())'."
    }
    $menu = [DesktopFighterTrayTest.NativeMethods]::SendMessage(
        $popupWindow,
        0x01E1,
        [IntPtr]::Zero,
        [IntPtr]::Zero
    )
    if ($menu -eq [IntPtr]::Zero) {
        throw "Native popup menu handle was not available."
    }
    return [PSCustomObject]@{ Window = $popupWindow; Menu = $menu }
}

function Select-TrayItem(
    [System.Drawing.Point]$trayPoint,
    [int]$itemIndex,
    [string]$itemLabel,
    [int]$settleMilliseconds = 700
) {
    $popup = Open-TrayMenu $trayPoint
    $text = New-Object System.Text.StringBuilder 256
    [void][DesktopFighterTrayTest.NativeMethods]::GetMenuString(
        $popup.Menu,
        $itemIndex,
        $text,
        256,
        0x400
    )
    if ([string]::IsNullOrWhiteSpace($text.ToString())) {
        throw "Tray item '$itemLabel' at index $itemIndex had no text."
    }
    Write-Host "TRAY_ITEM_$itemLabel=$($text.ToString())"
    $itemRect = New-Object DesktopFighterTrayTest.NativeMethods+Rect
    if (-not [DesktopFighterTrayTest.NativeMethods]::GetMenuItemRect(
        $popup.Window,
        $popup.Menu,
        $itemIndex,
        [ref]$itemRect
    )) {
        throw "Could not resolve the tray item rectangle for '$itemLabel'."
    }
    $itemPoint = [System.Drawing.Point]::new(
        [int](($itemRect.Left + $itemRect.Right) / 2),
        [int](($itemRect.Top + $itemRect.Bottom) / 2)
    )
    Write-Host "TRAY_RECT_$itemLabel=$($itemRect.Left),$($itemRect.Top),$($itemRect.Right),$($itemRect.Bottom)"
    Invoke-MouseButton $itemPoint $false
    Start-Sleep -Milliseconds $settleMilliseconds
}

function Get-TrayItemText(
    [System.Drawing.Point]$trayPoint,
    [int]$itemIndex
) {
    $popup = Open-TrayMenu $trayPoint
    $text = New-Object System.Text.StringBuilder 256
    [void][DesktopFighterTrayTest.NativeMethods]::GetMenuString(
        $popup.Menu,
        $itemIndex,
        $text,
        256,
        0x400
    )
    [System.Windows.Forms.SendKeys]::SendWait("{ESC}")
    Start-Sleep -Milliseconds 100
    return $text.ToString()
}

function Get-MainWindow([int[]]$processIds) {
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        foreach ($processId in $processIds) {
            $window = [DesktopFighterTrayTest.NativeMethods]::FindVisibleWindowForProcess($processId)
            if ($window -ne [IntPtr]::Zero) {
                return $window
            }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "Desktop Fighter main window was not found."
}

function Get-RedBorderSamples([IntPtr]$window) {
    $windowRect = New-Object DesktopFighterTrayTest.NativeMethods+Rect
    if (-not [DesktopFighterTrayTest.NativeMethods]::GetWindowRect($window, [ref]$windowRect)) {
        throw "Could not read the Desktop Fighter window rectangle."
    }
    $width = $windowRect.Right - $windowRect.Left
    $bitmap = New-Object System.Drawing.Bitmap $width, 6
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($windowRect.Left, $windowRect.Top, 0, 0, $bitmap.Size)
        $redSamples = 0
        for ($x = 4; $x -lt $width - 4; $x += 16) {
            $color = $bitmap.GetPixel($x, 2)
            if ($color.R -gt 220 -and $color.G -lt 100 -and $color.B -lt 100) {
                $redSamples++
            }
        }
        return $redSamples
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

function Get-WindowContentStats([IntPtr]$window, [string]$capturePath) {
    $windowRect = New-Object DesktopFighterTrayTest.NativeMethods+Rect
    if (-not [DesktopFighterTrayTest.NativeMethods]::GetWindowRect($window, [ref]$windowRect)) {
        throw "Could not read the Desktop Fighter window rectangle."
    }
    $width = $windowRect.Right - $windowRect.Left
    $height = $windowRect.Bottom - $windowRect.Top
    $bitmap = New-Object System.Drawing.Bitmap $width, $height
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($windowRect.Left, $windowRect.Top, 0, 0, $bitmap.Size)
        $bitmap.Save($capturePath, [System.Drawing.Imaging.ImageFormat]::Png)
        $orangeSamples = 0
        $darkSamples = 0
        $whiteSamples = 0
        for ($y = 4; $y -lt $height - 4; $y += 2) {
            for ($x = 4; $x -lt $width - 4; $x += 2) {
                $color = $bitmap.GetPixel($x, $y)
                if ($color.R -gt 210 -and $color.G -ge 100 -and $color.G -lt 200 -and $color.B -lt 110) {
                    $orangeSamples++
                }
                if ($color.R -lt 50 -and $color.G -lt 50 -and $color.B -lt 65) {
                    $darkSamples++
                }
                if ($color.R -gt 240 -and $color.G -gt 240 -and $color.B -gt 240) {
                    $whiteSamples++
                }
            }
        }
        return [PSCustomObject]@{
            Orange = $orangeSamples
            Dark = $darkSamples
            White = $whiteSamples
            Capture = $capturePath
        }
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

& $csharpCompiler /nologo /target:exe /out:$probePath `
    /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $probeSource
if ($LASTEXITCODE -ne 0) {
    throw "Failed to compile the click-through probe."
}

$initialProcessIds = @(
    Get-Process -Name "desktop-fighter" -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty Id
)
$testProcessIds = @()
$testPassed = $false
try {
    Start-Process -FilePath $gamePath -WorkingDirectory $buildDirectory | Out-Null
    Start-Sleep -Milliseconds 1500
    $testProcessIds = @(
        Get-Process -Name "desktop-fighter" -ErrorAction Stop |
            Where-Object { $initialProcessIds -notcontains $_.Id } |
            Select-Object -ExpandProperty Id
    )
    if ($testProcessIds.Count -eq 0) {
        throw "Desktop Fighter did not start."
    }

    $mainWindow = Get-MainWindow $testProcessIds
    $trayPoint = Get-TrayPoint

    $enterSettleMilliseconds = 700
    if ($RapidReopen) {
        $enterSettleMilliseconds = 20
    }
    Select-TrayItem $trayPoint $controlMenuIndex "ENTER_CONTROL" $enterSettleMilliseconds
    $borderBeforeMenu = Get-RedBorderSamples $mainWindow
    $foregroundBeforeMenu = [DesktopFighterTrayTest.NativeMethods]::GetForegroundWindow()
    if ($foregroundBeforeMenu -ne $mainWindow) {
        throw "Desktop Fighter was not focused before reopening its tray menu."
    }
    $contentBeforeMenu = Get-WindowContentStats $mainWindow $capturePaths.Before

    $controlMenu = Open-TrayMenu $trayPoint 30
    $firstItemText = New-Object System.Text.StringBuilder 256
    [void][DesktopFighterTrayTest.NativeMethods]::GetMenuString(
        $controlMenu.Menu,
        $controlMenuIndex,
        $firstItemText,
        256,
        0x400
    )
    Write-Host "TRAY_ITEM_WITH_MENU_OPEN=$($firstItemText.ToString())"
    Start-Sleep -Milliseconds 250
    $trayMenuStillVisible = [DesktopFighterTrayTest.NativeMethods]::IsWindowVisible($controlMenu.Window)
    $borderWithMenuOpen = Get-RedBorderSamples $mainWindow
    $contentWithMenuOpen = Get-WindowContentStats $mainWindow $capturePaths.MenuOpen
    $windowVisible = [DesktopFighterTrayTest.NativeMethods]::IsWindowVisible($mainWindow)
    $windowIconic = [DesktopFighterTrayTest.NativeMethods]::IsIconic($mainWindow)
    [System.Windows.Forms.SendKeys]::SendWait("{ESC}")
    Start-Sleep -Milliseconds 50
    $contentAfterMenu50 = Get-WindowContentStats $mainWindow $capturePaths.After50
    Start-Sleep -Milliseconds 250
    $contentAfterMenu300 = Get-WindowContentStats $mainWindow $capturePaths.After300
    Start-Sleep -Milliseconds 700
    $contentAfterMenu1000 = Get-WindowContentStats $mainWindow $capturePaths.After1000

    Write-Host "TRAY_MENU_VISIBLE=$trayMenuStillVisible WINDOW_VISIBLE=$windowVisible ICONIC=$windowIconic BORDER_BEFORE=$borderBeforeMenu BORDER_MENU=$borderWithMenuOpen"
    Write-Host "CONTENT_BEFORE orange=$($contentBeforeMenu.Orange) dark=$($contentBeforeMenu.Dark) white=$($contentBeforeMenu.White) capture=$($contentBeforeMenu.Capture)"
    Write-Host "CONTENT_MENU orange=$($contentWithMenuOpen.Orange) dark=$($contentWithMenuOpen.Dark) white=$($contentWithMenuOpen.White) capture=$($contentWithMenuOpen.Capture)"
    Write-Host "CONTENT_AFTER_50 orange=$($contentAfterMenu50.Orange) dark=$($contentAfterMenu50.Dark) white=$($contentAfterMenu50.White) capture=$($contentAfterMenu50.Capture)"
    Write-Host "CONTENT_AFTER_300 orange=$($contentAfterMenu300.Orange) dark=$($contentAfterMenu300.Dark) white=$($contentAfterMenu300.White) capture=$($contentAfterMenu300.Capture)"
    Write-Host "CONTENT_AFTER_1000 orange=$($contentAfterMenu1000.Orange) dark=$($contentAfterMenu1000.Dark) white=$($contentAfterMenu1000.White) capture=$($contentAfterMenu1000.Capture)"
    $minimumOrange = [Math]::Max(20, $contentBeforeMenu.Orange / 2)
    if (
        -not $trayMenuStillVisible -or
        -not $windowVisible -or
        $windowIconic -or
        $borderWithMenuOpen -lt [Math]::Max(4, $borderBeforeMenu / 2) -or
        $contentWithMenuOpen.Orange -lt $minimumOrange -or
        $contentAfterMenu50.Orange -lt $minimumOrange -or
        $contentAfterMenu300.Orange -lt $minimumOrange -or
        $contentAfterMenu1000.Orange -lt $minimumOrange
    ) {
        throw "REGRESSION_1 window content disappeared when its focused control mode lost focus to the tray menu."
    }

    $focusForm = New-Object System.Windows.Forms.Form
    $focusForm.Text = "Desktop Fighter focus regression probe"
    $focusForm.Show()
    [System.Windows.Forms.Application]::DoEvents()
    [void][DesktopFighterTrayTest.NativeMethods]::SetForegroundWindow($focusForm.Handle)
    Start-Sleep -Milliseconds 500
    if ([DesktopFighterTrayTest.NativeMethods]::GetForegroundWindow() -ne $focusForm.Handle) {
        throw "Focus probe did not take foreground focus from Desktop Fighter."
    }
    $suspendedExStyle = [DesktopFighterTrayTest.NativeMethods]::GetWindowLongPtr(
        $mainWindow,
        -20
    ).ToInt64()
    Write-Host "WINDOW_EXSTYLE_SUSPENDED=0x$($suspendedExStyle.ToString('X'))"
    if (
        ($suspendedExStyle -band 0x20) -eq 0 -or
        ($suspendedExStyle -band 0x08000000) -ne 0
    ) {
        throw "REGRESSION_3 focus loss did not apply activatable mouse passthrough."
    }

    [void][DesktopFighterTrayTest.NativeMethods]::SetForegroundWindow($mainWindow)
    Start-Sleep -Milliseconds 700
    if ([DesktopFighterTrayTest.NativeMethods]::GetForegroundWindow() -ne $mainWindow) {
        throw "REGRESSION_4 suspended Desktop Fighter window could not regain focus."
    }
    $resumedExStyle = [DesktopFighterTrayTest.NativeMethods]::GetWindowLongPtr(
        $mainWindow,
        -20
    ).ToInt64()
    Write-Host "WINDOW_EXSTYLE_RESUMED=0x$($resumedExStyle.ToString('X'))"
    if (($resumedExStyle -band 0x20) -ne 0) {
        throw "REGRESSION_5 control mode remained mouse-passthrough after focus returned."
    }
    $focusForm.Close()
    $resumedItemText = Get-TrayItemText $trayPoint $controlMenuIndex
    Write-Host "TRAY_ITEM_RESUMED=$resumedItemText"
    if ($resumedItemText -ne "操控中") {
        throw "REGRESSION_6 control mode did not resume after focus returned."
    }

    [void][DesktopFighterTrayTest.NativeMethods]::SetForegroundWindow($mainWindow)
    Start-Sleep -Milliseconds 500
    if ([DesktopFighterTrayTest.NativeMethods]::GetForegroundWindow() -ne $mainWindow) {
        throw "Desktop Fighter was not focused before testing Escape."
    }
    [DesktopFighterTrayTest.NativeMethods]::keybd_event(0x1B, 0x01, 0, [UIntPtr]::Zero)
    [DesktopFighterTrayTest.NativeMethods]::keybd_event(0x1B, 0x01, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 700
    $passiveExStyle = [DesktopFighterTrayTest.NativeMethods]::GetWindowLongPtr(
        $mainWindow,
        -20
    ).ToInt64()
    Write-Host "WINDOW_EXSTYLE_AFTER_ESCAPE=0x$($passiveExStyle.ToString('X'))"
    if (
        ($passiveExStyle -band 0x20) -eq 0 -or
        ($passiveExStyle -band 0x08000000) -eq 0
    ) {
        throw "REGRESSION_7 Escape did not restore passive window input flags."
    }
    $escapedItemText = Get-TrayItemText $trayPoint $controlMenuIndex
    Write-Host "TRAY_ITEM_AFTER_ESCAPE=$escapedItemText"
    if ($escapedItemText -ne "进入操控") {
        throw "REGRESSION_8 Escape did not exit control mode to passive."
    }

    Invoke-MouseButton $trayPoint $false
    Start-Sleep -Milliseconds 500
    if (
        -not [DesktopFighterTrayTest.NativeMethods]::IsWindowVisible($mainWindow) -or
        [DesktopFighterTrayTest.NativeMethods]::IsIconic($mainWindow)
    ) {
        throw "REGRESSION_9 left-clicking the tray icon hid the game window."
    }

    Select-TrayItem $trayPoint $windowMenuIndex "HIDE_WINDOW"
    if (-not [DesktopFighterTrayTest.NativeMethods]::IsIconic($mainWindow)) {
        throw "Desktop Fighter did not minimize after selecting Hide Window."
    }

    Select-TrayItem $trayPoint $windowMenuIndex "SHOW_WINDOW"
    Start-Sleep -Milliseconds 1000
    & $probePath
    if ($LASTEXITCODE -ne 0) {
        throw "REGRESSION_2 click-through failed after Hide Window -> Show Window."
    }

    Write-Host "Tray window-state regression test passed."
    $testPassed = $true
} finally {
    foreach ($processId in $testProcessIds) {
        Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $probePath) {
        Remove-Item -LiteralPath $probePath -Force
    }
    $existingCaptures = @($capturePaths.Values | Where-Object { Test-Path -LiteralPath $_ })
    if ($testPassed) {
        foreach ($capturePath in $existingCaptures) {
            Remove-Item -LiteralPath $capturePath -Force
        }
    } elseif ($existingCaptures.Count -gt 0) {
        Write-Warning "Tray regression captures were retained for diagnosis: $($existingCaptures -join ', ')"
    }
}
