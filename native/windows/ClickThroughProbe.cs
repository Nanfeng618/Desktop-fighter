using System;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

internal static class ClickThroughProbe
{
    private const int GwlExStyle = -20;
    private const uint GaRoot = 2;
    private static readonly IntPtr HwndTopmost = new IntPtr(-1);
    private const uint SwpNoActivate = 0x0010;
    private const uint InputMouse = 0;
    private const uint MouseeventfLeftdown = 0x0002;
    private const uint MouseeventfLeftup = 0x0004;

    private delegate bool EnumWindowsProc(IntPtr window, IntPtr state);

    [StructLayout(LayoutKind.Sequential)]
    private struct Rect
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct PointNative
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Input
    {
        public uint Type;
        public MouseInput Mouse;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MouseInput
    {
        public int Dx;
        public int Dy;
        public uint MouseData;
        public uint Flags;
        public uint Time;
        public IntPtr ExtraInfo;
    }

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr state);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool IsWindowEnabled(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr window, int command);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr window, out Rect rect);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr(IntPtr window, int index);

    [DllImport("user32.dll")]
    private static extern IntPtr WindowFromPoint(PointNative point);

    [DllImport("user32.dll")]
    private static extern IntPtr GetAncestor(IntPtr window, uint flags);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(
        IntPtr window,
        IntPtr insertAfter,
        int x,
        int y,
        int width,
        int height,
        uint flags);

    [DllImport("user32.dll")]
    private static extern bool SetCursorPos(int x, int y);

    [DllImport("user32.dll")]
    private static extern bool GetCursorPos(out PointNative point);

    [DllImport("user32.dll")]
    private static extern uint SendInput(uint inputCount, Input[] inputs, int size);

    [STAThread]
    private static int Main()
    {
        Process[] processes = Process.GetProcessesByName("desktop-fighter");
        if (processes.Length != 1)
        {
            Console.Error.WriteLine("PROBE_ERROR expected exactly one desktop-fighter process, found " + processes.Length);
            return 2;
        }

        IntPtr gameWindow = FindLargestWindow((uint)processes[0].Id);
        Rect gameRect;
        if (gameWindow == IntPtr.Zero || !GetWindowRect(gameWindow, out gameRect))
        {
            Console.Error.WriteLine("PROBE_ERROR game window not found");
            return 2;
        }

        if (!IsWindowVisible(gameWindow) || IsIconic(gameWindow))
        {
            Console.WriteLine("PROBE_RESTORE hidden_or_minimized_game_window");
            ShowWindow(gameWindow, 9);
            System.Threading.Thread.Sleep(250);
            GetWindowRect(gameWindow, out gameRect);
        }

        long exStyle = GetWindowLongPtr(gameWindow, GwlExStyle).ToInt64();
        int probeX = gameRect.Left + Math.Min(120, Math.Max(20, (gameRect.Right - gameRect.Left) / 4));
        int probeY = gameRect.Top + Math.Min(100, Math.Max(20, (gameRect.Bottom - gameRect.Top) / 2));
        PointNative originalCursor;
        GetCursorPos(out originalCursor);

        bool clickReceived = false;
        Application.EnableVisualStyles();
        using (Form form = new Form())
        using (Timer injectTimer = new Timer())
        using (Timer finishTimer = new Timer())
        {
            form.Text = "Desktop Fighter click-through probe";
            form.FormBorderStyle = FormBorderStyle.None;
            form.ShowInTaskbar = false;
            form.StartPosition = FormStartPosition.Manual;
            form.Bounds = new Rectangle(probeX - 40, probeY - 40, 80, 80);
            form.BackColor = Color.Blue;
            form.MouseDown += delegate { clickReceived = true; };
            form.Shown += delegate
            {
                SetWindowPos(form.Handle, HwndTopmost, 0, 0, 0, 0, SwpNoActivate | 0x0001 | 0x0002);
                SetWindowPos(gameWindow, HwndTopmost, 0, 0, 0, 0, SwpNoActivate | 0x0001 | 0x0002);
                injectTimer.Start();
                finishTimer.Start();
            };

            injectTimer.Interval = 250;
            injectTimer.Tick += delegate
            {
                injectTimer.Stop();
                SetCursorPos(probeX, probeY);
                PointNative point = new PointNative { X = probeX, Y = probeY };
                IntPtr hitWindow = WindowFromPoint(point);
                IntPtr hitRoot = GetAncestor(hitWindow, GaRoot);
                uint hitProcessId;
                GetWindowThreadProcessId(hitWindow, out hitProcessId);
                Console.WriteLine(
                    "PROBE_BEFORE_CLICK game=0x{0:X} hit=0x{1:X} root=0x{2:X} hit_pid={3} exstyle=0x{4:X} enabled={5}",
                    gameWindow.ToInt64(),
                    hitWindow.ToInt64(),
                    hitRoot.ToInt64(),
                    hitProcessId,
                    exStyle,
                    IsWindowEnabled(gameWindow));

                Input[] inputs = new Input[2];
                inputs[0].Type = InputMouse;
                inputs[0].Mouse.Flags = MouseeventfLeftdown;
                inputs[1].Type = InputMouse;
                inputs[1].Mouse.Flags = MouseeventfLeftup;
                SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(Input)));
            };

            finishTimer.Interval = 900;
            finishTimer.Tick += delegate
            {
                finishTimer.Stop();
                form.Close();
            };

            Application.Run(form);
        }

        SetCursorPos(originalCursor.X, originalCursor.Y);
        Console.WriteLine(clickReceived ? "PROBE_PASS lower window received click" : "PROBE_FAIL lower window did not receive click");
        return clickReceived ? 0 : 1;
    }

    private static IntPtr FindLargestWindow(uint processId)
    {
        IntPtr result = IntPtr.Zero;
        long largestArea = 0;
        EnumWindows(delegate(IntPtr window, IntPtr state)
        {
            uint windowProcessId;
            GetWindowThreadProcessId(window, out windowProcessId);
            if (windowProcessId != processId)
            {
                return true;
            }

            Rect rect;
            if (!GetWindowRect(window, out rect))
            {
                return true;
            }

            long area = (long)(rect.Right - rect.Left) * (rect.Bottom - rect.Top);
            Console.WriteLine(
                "PROBE_WINDOW hwnd=0x{0:X} visible={1} iconic={2} rect={3},{4},{5},{6} exstyle=0x{7:X}",
                window.ToInt64(),
                IsWindowVisible(window),
                IsIconic(window),
                rect.Left,
                rect.Top,
                rect.Right,
                rect.Bottom,
                GetWindowLongPtr(window, GwlExStyle).ToInt64());
            if (area > largestArea)
            {
                largestArea = area;
                result = window;
            }
            return true;
        }, IntPtr.Zero);
        return result;
    }
}
