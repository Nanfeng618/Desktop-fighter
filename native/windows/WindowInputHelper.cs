using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

internal static class WindowInputHelper
{
    private const int GwlExStyle = -20;
    private const long WsExLayered = 0x00080000L;
    private const long WsExTransparent = 0x00000020L;
    private const long WsExNoActivate = 0x08000000L;
    private const uint LwaAlpha = 0x00000002;
    private const uint SwpNoSize = 0x0001;
    private const uint SwpNoMove = 0x0002;
    private const uint SwpNoZOrder = 0x0004;
    private const uint SwpNoActivate = 0x0010;
    private const uint SwpFrameChanged = 0x0020;

    private delegate bool EnumWindowsProc(IntPtr window, IntPtr state);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr state);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool EnableWindow(IntPtr window, bool enable);

    [DllImport("user32.dll")]
    private static extern bool IsWindowEnabled(IntPtr window);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetLayeredWindowAttributes(
        IntPtr window,
        uint colorKey,
        byte alpha,
        uint flags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr window, StringBuilder text, int maxCount);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr(IntPtr window, int index);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    private static extern IntPtr SetWindowLongPtr(IntPtr window, int index, IntPtr value);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(
        IntPtr window,
        IntPtr insertAfter,
        int x,
        int y,
        int width,
        int height,
        uint flags);

    private static int Main(string[] args)
    {
        if (args.Length != 2)
        {
            Console.Error.WriteLine("Usage: WindowInputHelper <pid> <passthrough|suspended|interactive>");
            return 2;
        }

        int processId;
        if (!int.TryParse(args[0], out processId) || processId <= 0)
        {
            Console.Error.WriteLine("Invalid process ID.");
            return 2;
        }

        string mode = args[1];
        if (mode != "passthrough" && mode != "suspended" && mode != "interactive")
        {
            Console.Error.WriteLine("Invalid mode.");
            return 2;
        }

        bool mousePassthrough = mode != "interactive";
        bool preventActivation = mode == "passthrough";

        Process process;
        try
        {
            process = Process.GetProcessById(processId);
        }
        catch (ArgumentException)
        {
            Console.Error.WriteLine("Target process does not exist.");
            return 3;
        }

        if (!string.Equals(process.ProcessName, "desktop-fighter", StringComparison.OrdinalIgnoreCase))
        {
            Console.Error.WriteLine("Refusing to modify an unexpected process: " + process.ProcessName);
            return 4;
        }

        IntPtr targetWindow = IntPtr.Zero;
        for (int attempt = 0; attempt < 20 && targetWindow == IntPtr.Zero; attempt++)
        {
            targetWindow = FindDesktopFighterWindow((uint)processId);
            if (targetWindow == IntPtr.Zero)
            {
                Thread.Sleep(100);
            }
        }
        if (targetWindow == IntPtr.Zero)
        {
            Console.Error.WriteLine("Desktop Fighter window was not found.");
            return 5;
        }

        long style = GetWindowLongPtr(targetWindow, GwlExStyle).ToInt64();
        style |= WsExLayered;
        if (mousePassthrough)
        {
            style |= WsExTransparent;
        }
        else
        {
            style &= ~WsExTransparent;
        }
        if (preventActivation)
        {
            style |= WsExNoActivate;
        }
        else
        {
            style &= ~WsExNoActivate;
        }

        SetWindowLongPtr(targetWindow, GwlExStyle, new IntPtr(style));
        SetWindowPos(
            targetWindow,
            IntPtr.Zero,
            0,
            0,
            0,
            0,
            SwpNoSize | SwpNoMove | SwpNoZOrder | SwpNoActivate | SwpFrameChanged);

        // Explicitly initialize the Win32 layered-window path. Merely setting
        // WS_EX_LAYERED is insufficient according to the Win32 contract.
        EnableWindow(targetWindow, true);
        if (!SetLayeredWindowAttributes(targetWindow, 0, 255, LwaAlpha))
        {
            Console.Error.WriteLine(
                "SetLayeredWindowAttributes failed: " + Marshal.GetLastWin32Error());
            return 6;
        }

        if (!IsWindowEnabled(targetWindow))
        {
            Console.Error.WriteLine("Desktop fighter window unexpectedly remained disabled.");
            return 7;
        }

        Console.WriteLine(mode);
        return 0;
    }

    private static IntPtr FindDesktopFighterWindow(uint processId)
    {
        IntPtr result = IntPtr.Zero;
        EnumWindows(delegate(IntPtr window, IntPtr state)
        {
            uint windowProcessId;
            GetWindowThreadProcessId(window, out windowProcessId);
            if (windowProcessId != processId || !IsWindowVisible(window))
            {
                return true;
            }

            result = window;
            return false;
        }, IntPtr.Zero);
        return result;
    }
}
