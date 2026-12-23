using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;

namespace CookOS
{
    /// <summary>Precision Forge colors and the few building blocks every panel shares.</summary>
    static class Forge
    {
        public static readonly Brush Bg = Hex("#101215");
        public static readonly Brush Panel = Hex("#FA101215");
        public static readonly Brush Well = Hex("#0A0C0E");
        public static readonly Brush Raised = Hex("#232830");
        public static readonly Brush Line = Hex("#2D343E");
        public static readonly Brush Ink = Hex("#F1F3F5");
        public static readonly Brush Muted = Hex("#8D97A6");
        public static readonly Brush Scarlet = Hex("#E84438");
        public static readonly Brush Steel = Hex("#9BB4CE");
        public static readonly Brush Cobalt = Hex("#4F8DFF");
        public static readonly Brush Cyan = Hex("#68C7E8");
        public static readonly Brush Violet = Hex("#9B8AFF");
        public static readonly Brush Brass = Hex("#F0B84A");
        public static readonly Brush White = Hex("#FFFFFF");
        public static readonly Brush Clear = Hex("#01000000");   // Invisible, but still takes clicks.

        public static readonly FontFamily Sans = new FontFamily("Segoe UI Variable Text, Segoe UI");
        public static readonly FontFamily Mono = new FontFamily("Hack Nerd Font Mono, Cascadia Mono, Consolas");
        public static readonly FontFamily Icons = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets");

        public static readonly string[] Names = { "Development", "Web", "Terminal", "Knowledge", "School",
                                                  "Communication", "Research", "Media", "Miscellaneous" };

        public static Brush Hex(string text)
        {
            var brush = new SolidColorBrush((Color)ColorConverter.ConvertFromString(text));
            brush.Freeze();
            return brush;
        }

        public static bool Still { get { return !SystemParameters.ClientAreaAnimation; } }

        public static TextBlock Text(string text, double size, Brush brush, bool bold)
        {
            return new TextBlock
            {
                Text = text, FontSize = size, Foreground = brush, FontFamily = Sans,
                FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal,
                VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis
            };
        }

        public static TextBlock Icon(string glyph, double size, Brush brush)
        {
            var t = Text(glyph, size, brush, false);
            t.FontFamily = Icons;
            return t;
        }

        /// <summary>A borderless button that is only its content.</summary>
        public static Border Button(UIElement content, Action action)
        {
            var b = new Border { Child = content, Background = Clear, Cursor = Cursors.Hand };
            b.MouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e) { e.Handled = true; action(); };
            return b;
        }

        public static FormattedText Measure(string text, double size, Brush brush, FontWeight weight)
        {
#pragma warning disable 618
            return new FormattedText(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
                new Typeface(Sans, FontStyles.Normal, weight, FontStretches.Normal), size, brush);
#pragma warning restore 618
        }

        /// <summary>A see-through window that stays out of Alt+Tab and out of the way of GlazeWM.</summary>
        public static void Chromeless(Window w, bool takesFocus)
        {
            w.WindowStyle = WindowStyle.None;
            w.AllowsTransparency = true;
            w.Background = Brushes.Transparent;
            w.ResizeMode = ResizeMode.NoResize;
            w.ShowInTaskbar = false;
            w.Topmost = true;
            w.ShowActivated = takesFocus;
            w.UseLayoutRounding = true;
            TextOptions.SetTextFormattingMode(w, TextFormattingMode.Display);
            w.SourceInitialized += delegate
            {
                IntPtr h = new WindowInteropHelper(w).Handle;
                int style = Native.GetWindowLong(h, -20) | 0x80;      // tool window
                if (!takesFocus) style |= 0x08000000;                  // never activates
                Native.SetWindowLong(h, -20, style);
            };
        }
    }

    /// <summary>Small choices that survive a restart, one key=value per line.</summary>
    static class Settings
    {
        public static readonly string Folder = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "CookOS");
        static readonly string file = Path.Combine(Folder, "bar.txt");
        static readonly Dictionary<string, string> all = Load();

        static Dictionary<string, string> Load()
        {
            var d = new Dictionary<string, string>();
            Directory.CreateDirectory(Folder);
            if (File.Exists(file))
                foreach (string line in File.ReadAllLines(file))
                {
                    int i = line.IndexOf('=');
                    if (i > 0) d[line.Substring(0, i)] = line.Substring(i + 1);
                }
            return d;
        }

        public static bool Get(string key) { return all.ContainsKey(key) && all[key] == "1"; }

        public static void Set(string key, bool value)
        {
            all[key] = value ? "1" : "0";
            var lines = new List<string>();
            foreach (var pair in all) lines.Add(pair.Key + "=" + pair.Value);
            File.WriteAllLines(file, lines);
        }

        public static void Log(string text)
        {
            try { File.AppendAllText(Path.Combine(Folder, "bar.log"), DateTime.Now.ToString("s") + "  " + text + "\r\n"); }
            catch (IOException) { }
        }
    }

    static class Native
    {
        [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
        [StructLayout(LayoutKind.Sequential)]
        public struct APPBARDATA
        {
            public int cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge;
            public RECT rc; public IntPtr lParam;
        }
        [StructLayout(LayoutKind.Sequential)]
        public struct MEMORYSTATUSEX
        {
            public uint dwLength, dwMemoryLoad;
            public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile, c, d, e;
        }
        [StructLayout(LayoutKind.Sequential)]
        public struct JOBLIMITS
        {
            public long PerProcessUserTimeLimit, PerJobUserTimeLimit;
            public uint LimitFlags; public UIntPtr MinWorkingSet, MaxWorkingSet;
            public uint ActiveProcessLimit; public UIntPtr Affinity; public uint PriorityClass, SchedulingClass;
            public ulong i1, i2, i3, i4, i5, i6;
            public UIntPtr m1, m2, m3, m4;
        }

        [DllImport("shell32.dll")] public static extern UIntPtr SHAppBarMessage(uint msg, ref APPBARDATA data);
        [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
        [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern uint RegisterWindowMessage(string s);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint flags);
        [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
        [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
        [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
        [DllImport("user32.dll", EntryPoint = "GetClassLongPtrW")] public static extern IntPtr GetClassLongPtr(IntPtr h, int i);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
        [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
        [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        public static extern bool QueryFullProcessImageName(IntPtr h, uint flags, System.Text.StringBuilder s, ref uint size);
        [DllImport("kernel32.dll")] public static extern ulong GetTickCount64();
        [DllImport("kernel32.dll")] public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX m);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr CreateJobObject(IntPtr a, string name);
        [DllImport("kernel32.dll")] public static extern bool SetInformationJobObject(IntPtr job, int cls, ref JOBLIMITS info, int size);
        [DllImport("kernel32.dll")] public static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
        [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
        public static extern int mciSendString(string cmd, System.Text.StringBuilder ret, int len, IntPtr cb);
        [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
        public static extern bool mciGetErrorString(int code, System.Text.StringBuilder ret, int len);
    }
}
