using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace CookOS
{
    /// <summary>Names and icons for the programs GlazeWM lists.</summary>
    static class Apps
    {
        static readonly Dictionary<string, string> names = new Dictionary<string, string>();
        static readonly Dictionary<string, ImageSource> icons = new Dictionary<string, ImageSource>();

        static string PathOf(IntPtr window)
        {
            uint pid;
            Native.GetWindowThreadProcessId(window, out pid);
            IntPtr p = Native.OpenProcess(0x1000, false, pid);
            if (p == IntPtr.Zero) return null;
            var text = new StringBuilder(1024);
            uint size = 1024;
            bool ok = Native.QueryFullProcessImageName(p, 0, text, ref size);
            Native.CloseHandle(p);
            return ok ? text.ToString() : null;
        }

        /// <summary>"T3 Code (Nightly)" reads as "T3 Code" where space is short.</summary>
        public static string Name(Tile tile)
        {
            string name;
            if (names.TryGetValue(tile.Process, out name)) return name;
            name = tile.Process;
            try
            {
                string path = PathOf(tile.Handle);
                string told = path == null ? null : FileVersionInfo.GetVersionInfo(path).FileDescription;
                if (tile.Process == "ApplicationFrameHost") return tile.Title;      // Store apps share one host.
                if (tile.Process == "WindowsTerminal") told = "Terminal";
                if (!string.IsNullOrWhiteSpace(told) && told.Length < 32) name = told;
            }
            catch (IOException) { }
            name = Regex.Replace(name, @"\s*\(.*\)$", "");
            names[tile.Process] = name;
            return name;
        }

        public static ImageSource Icon(Tile tile)
        {
            ImageSource icon;
            string key = tile.Process == "ApplicationFrameHost" ? tile.Title : tile.Process;
            if (icons.TryGetValue(key, out icon)) return icon;
            icon = FromFile(PathOf(tile.Handle)) ?? FromWindow(tile.Handle);
            if (icon != null) icons[key] = icon;
            return icon;
        }

        static ImageSource FromWindow(IntPtr h)
        {
            IntPtr i;
            Native.SendMessageTimeout(h, 0x7F, new IntPtr(1), IntPtr.Zero, 2, 100, out i);
            if (i == IntPtr.Zero) i = Native.GetClassLongPtr(h, -14);
            return Copy(i);
        }

        static ImageSource FromFile(string path)
        {
            if (path == null || path.EndsWith("ApplicationFrameHost.exe", StringComparison.OrdinalIgnoreCase)) return null;
            try { using (var i = System.Drawing.Icon.ExtractAssociatedIcon(path)) return i == null ? null : Copy(i.Handle); }
            catch (ArgumentException) { return null; }
            catch (IOException) { return null; }
        }

        static ImageSource Copy(IntPtr icon)
        {
            if (icon == IntPtr.Zero) return null;
            try
            {
                BitmapSource b = Imaging.CreateBitmapSourceFromHIcon(icon, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
                b.Freeze();
                return b;
            }
            catch (System.Runtime.InteropServices.COMException) { return null; }
        }
    }

    /// <summary>A small drawing of one workspace: a block per window, where that window sits.</summary>
    static class FloorPlan
    {
        const double W = 112, H = 70, Inset = 3, Gap = 2;

        public static FrameworkElement Draw(Space space, bool current)
        {
            var canvas = new Canvas { Width = W, Height = H };
            List<Tile> all = space == null ? new List<Tile>() : space.Tiles;
            List<Tile> tiled = all.Where(t => t.State == "tiling").ToList();
            List<Tile> full = all.Where(t => t.State == "fullscreen").ToList();
            List<Tile> corner = all.Where(t => t.State == "floating").ToList();
            if (full.Count > 0) { corner.InsertRange(0, tiled); tiled = full.Take(1).ToList(); }

            foreach (Tile t in tiled)
            {
                Rect r = full.Count > 0 ? new Rect(0, 0, 1, 1) : t.Rect;
                double w = W - Inset * 2 + Gap, h = H - Inset * 2 + Gap;
                var box = new Border
                {
                    Width = Math.Max(r.Width * w - Gap, 4), Height = Math.Max(r.Height * h - Gap, 4),
                    CornerRadius = new CornerRadius(4), Background = Forge.Raised
                };
                box.Child = Label(t, box.Width, box.Height, full.Count > 0 && all.Count > 1);
                Canvas.SetLeft(box, Inset + r.X * w);
                Canvas.SetTop(box, Inset + r.Y * h);
                canvas.Children.Add(box);
            }
            if (corner.Count > 0)
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal };
                foreach (Tile t in corner.Take(2)) row.Children.Add(Picture(t, 15));
                if (corner.Count > 2) row.Children.Add(Forge.Text("+" + (corner.Count - 2), 9, Forge.Muted, false));
                var chip = new Border
                {
                    Child = row, Padding = new Thickness(3), CornerRadius = new CornerRadius(5), Background = Forge.Hex("#333944"),
                    BorderBrush = Forge.Hex("#80000000"), BorderThickness = new Thickness(1)
                };
                Canvas.SetRight(chip, 6);
                Canvas.SetBottom(chip, 6);
                canvas.Children.Add(chip);
            }
            var frame = new Grid { Width = W, Height = H };
            frame.Children.Add(new Border { CornerRadius = new CornerRadius(7), Background = all.Count == 0 ? Forge.Clear : Forge.Well });
            frame.Children.Add(canvas);
            frame.Children.Add(new Border
            {
                CornerRadius = new CornerRadius(7), BorderBrush = current ? Forge.Scarlet : space != null && space.Visible ? Forge.Steel : Forge.Line,
                BorderThickness = new Thickness(current ? 2 : 1)
            });
            return frame;
        }

        static UIElement Label(Tile t, double w, double h, bool expanded)
        {
            bool named = w >= 88 && h >= 44;
            var stack = new StackPanel { VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
            stack.Children.Add(Picture(t, Math.Max(8, Math.Min(named ? 24 : 22, Math.Min(w, h) - 4))));
            if (named)
            {
                TextBlock name = Forge.Text(Apps.Name(t), 10, Forge.Hex("#D9F1F3F5"), false);
                name.Margin = new Thickness(4, 3, 4, 0);
                name.HorizontalAlignment = HorizontalAlignment.Center;
                stack.Children.Add(name);
            }
            var grid = new Grid();
            grid.Children.Add(stack);
            if (expanded)
            {
                TextBlock arrow = Forge.Icon("\uE740", 8, Forge.Steel);
                arrow.HorizontalAlignment = HorizontalAlignment.Right;
                arrow.VerticalAlignment = VerticalAlignment.Top;
                arrow.Margin = new Thickness(4);
                grid.Children.Add(arrow);
            }
            return grid;
        }

        static UIElement Picture(Tile t, double side)
        {
            ImageSource icon = Apps.Icon(t);
            if (icon == null)
            {
                TextBlock letter = Forge.Text(Apps.Name(t).Substring(0, 1).ToUpperInvariant(), side * 0.6, Forge.Steel, true);
                letter.HorizontalAlignment = HorizontalAlignment.Center;
                return letter;
            }
            var image = new Image { Source = icon, Width = side, Height = side, Margin = new Thickness(1, 0, 1, 0) };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.HighQuality);
            return image;
        }
    }

    sealed class ControlCenter : Window
    {
        public Action<int> Go;
        public Action<string> Open;            // project, files, git, disk, keys, recordings, quit
        public Action ToggleVoice, Changed;

        readonly TextBlock health = Forge.Text("Checking this PC…", 12, Forge.Muted, false);
        Snapshot state = new Snapshot();
        bool recording, options;
        DateTime hidden = DateTime.MinValue;

        public ControlCenter()
        {
            Title = "CookOS Control Center";
            Forge.Chromeless(this, true);
            SizeToContent = SizeToContent.WidthAndHeight;
            Deactivated += delegate { Dismiss(); };
            PreviewKeyDown += delegate(object s, KeyEventArgs e) { if (e.Key == Key.Escape) Dismiss(); };
        }

        public void Dismiss() { if (IsVisible) { Hide(); options = false; hidden = DateTime.UtcNow; } }

        public void Toggle(Bar under, Snapshot now, bool isRecording)
        {
            // The click that closes the panel also lands on the bar. Do not reopen it.
            if (IsVisible || DateTime.UtcNow - hidden < TimeSpan.FromMilliseconds(250)) { Dismiss(); return; }
            Refresh(now, isRecording);
            double scale = Bar.Scale;
            var content = (FrameworkElement)Content;
            content.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            Point at = under.Indicator.PointToScreen(new Point(under.Indicator.ActualWidth / 2, 0));
            double width = content.DesiredSize.Width;
            Left = Math.Min(at.X / scale - width / 2, under.Screen.Right / scale - width - 8);
            Top = under.Screen.Top / scale + Bar.Thick + 6;
            Show();
            Activate();
            CheckHealth();
        }

        public void Refresh(Snapshot now, bool isRecording)
        {
            state = now;
            recording = isRecording;
            Content = Build();
        }

        public FrameworkElement Build()
        {
            var stack = new StackPanel { Width = 356 };
            if (health.Parent != null) ((Panel)health.Parent).Children.Remove(health);
            stack.Children.Add(Workspaces());
            health.Margin = new Thickness(0, 14, 0, 0);
            stack.Children.Add(health);
            stack.Children.Add(Voice());
            stack.Children.Add(Links());
            if (options) stack.Children.Add(Options());
            return new Border
            {
                Child = stack, Padding = new Thickness(16), CornerRadius = new CornerRadius(14), Background = Forge.Panel,
                BorderBrush = Forge.Line, BorderThickness = new Thickness(1)
            };
        }

        UIElement Workspaces()
        {
            var grid = new WrapPanel { Width = 366, Margin = new Thickness(0, 0, -10, -11) };
            for (int i = 1; i <= 9; i++)
            {
                int n = i;
                bool current = n == state.Current;
                Space space;
                state.Spaces.TryGetValue(n, out space);
                var caption = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 5, 0, 0) };
                caption.Children.Add(Forge.Text(n + "  ", 11.5, current ? Forge.Ink : Forge.Steel, current));
                TextBlock name = Forge.Text(Forge.Names[n - 1], 11.5, current ? Forge.Ink : Forge.Muted, current);
                caption.Children.Add(name);
                if (space != null && state.Screens.Count == 2) caption.Children.Add(Screens(space));
                var card = new StackPanel { Width = 112 };
                FrameworkElement plan = FloorPlan.Draw(space, current);
                card.Children.Add(plan);
                card.Children.Add(caption);
                Border button = Forge.Button(card, delegate { Dismiss(); Go(n); });
                button.Margin = new Thickness(0, 0, 10, 11);
                if (!current)
                {
                    button.MouseEnter += delegate { name.Foreground = Forge.Ink; };
                    button.MouseLeave += delegate { name.Foreground = Forge.Muted; };
                }
                button.ToolTip = space == null || space.Tiles.Count == 0 ? "Empty"
                    : string.Join(", ", space.Tiles.Select(Apps.Name).Distinct());
                grid.Children.Add(button);
            }
            return grid;
        }

        /// <summary>Two small screens. The filled one is where this workspace is now.</summary>
        static UIElement Screens(Space space)
        {
            var pair = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 1, 0, 0) };
            Brush ink = space.Visible ? Forge.Steel : Forge.Hex("#616B7A");
            for (int i = 0; i < 2; i++)
                pair.Children.Add(new Border
                {
                    Width = 7, Height = 6, Margin = new Thickness(0, 0, i == 0 ? 1 : 0, 0), CornerRadius = new CornerRadius(1.5),
                    BorderBrush = ink, BorderThickness = new Thickness(1), Background = i == space.Screen ? ink : Forge.Clear
                });
            return pair;
        }

        UIElement Voice()
        {
            Brush ink = recording ? Forge.White : Forge.Ink, soft = recording ? Forge.White : Forge.Steel;
            var row = new DockPanel();
            TextBlock key = Forge.Text("Caps Lock V", 11, soft, false);
            DockPanel.SetDock(key, Dock.Right);
            row.Children.Add(key);
            row.Children.Add(Forge.Icon(recording ? "\uE71A" : "\uE720", 13, soft));
            TextBlock text = Forge.Text(recording ? "Stop and copy" : "Record voice note", 12.5, ink, true);
            text.Margin = new Thickness(8, 0, 0, 0);
            row.Children.Add(text);
            Border b = Forge.Button(row, delegate { Dismiss(); ToggleVoice(); });
            b.Background = recording ? Forge.Hex("#C9372C") : Forge.Raised;
            b.CornerRadius = new CornerRadius(8);
            b.Padding = new Thickness(12, 9, 12, 9);
            b.Margin = new Thickness(0, 14, 0, 14);
            return b;
        }

        UIElement Links()
        {
            var row = new Grid();
            string[] titles = { "Projects", "Files", "Git", "Disk map", "Shortcuts", "Options" };
            string[] ids = { "project", "files", "git", "disk", "keys", "" };
            for (int i = 0; i < titles.Length; i++)
            {
                if (i > 0) row.ColumnDefinitions.Add(new ColumnDefinition());
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                string id = ids[i];
                Border link = Link(titles[i], id == "" && options ? Forge.Ink : Forge.Steel, delegate
                {
                    if (id == "") { options = !options; Content = Build(); return; }
                    Dismiss();
                    Open(id);
                });
                Grid.SetColumn(link, i * 2);
                row.Children.Add(link);
            }
            return row;
        }

        static Border Link(string title, Brush color, Action action)
        {
            TextBlock t = Forge.Text(title, 12, color, false);
            t.FontWeight = FontWeights.Medium;
            Border b = Forge.Button(t, action);
            b.Padding = new Thickness(0, 2, 0, 2);
            b.MouseEnter += delegate { t.Foreground = Forge.Ink; };
            b.MouseLeave += delegate { t.Foreground = color; };
            return b;
        }

        UIElement Options()
        {
            var stack = new StackPanel();
            stack.Children.Add(new Border { Height = 1, Background = Forge.Line, Margin = new Thickness(0, 14, 0, 5) });
            stack.Children.Add(Switch("Bar shows only the current workspace", "compact"));
            stack.Children.Add(Switch("Bar in one color", "plain"));
            stack.Children.Add(Switch("Voice notes copy the path, not the file", "voicepath"));
            var row = new DockPanel { Margin = new Thickness(0, 7, 0, 0) };
            Border quit = Link("Quit CookOS", Forge.Scarlet, delegate { Dismiss(); Open("quit"); });
            DockPanel.SetDock(quit, Dock.Right);
            row.Children.Add(quit);
            Border recordings = Link("Open recordings", Forge.Steel, delegate { Dismiss(); Open("recordings"); });
            recordings.HorizontalAlignment = HorizontalAlignment.Left;
            row.Children.Add(recordings);
            stack.Children.Add(row);
            return stack;
        }

        UIElement Switch(string title, string key)
        {
            bool on = Settings.Get(key);
            var pill = new Border
            {
                Width = 28, Height = 16, CornerRadius = new CornerRadius(8), Background = on ? Forge.Cobalt : Forge.Raised,
                Child = new System.Windows.Shapes.Ellipse
                {
                    Width = 12, Height = 12, Fill = Forge.White, Margin = new Thickness(2),
                    HorizontalAlignment = on ? HorizontalAlignment.Right : HorizontalAlignment.Left
                }
            };
            var row = new DockPanel();
            DockPanel.SetDock(pill, Dock.Right);
            row.Children.Add(pill);
            row.Children.Add(Forge.Text(title, 12, Forge.Ink, false));
            Border b = Forge.Button(row, delegate { Settings.Set(key, !on); Content = Build(); Changed(); });
            b.Padding = new Thickness(0, 5, 0, 5);
            return b;
        }

        /// <summary>One sentence. Color appears only when something needs attention.</summary>
        async void CheckHealth()
        {
            List<string> away = await Task.Run(() => Offline());
            var disk = new DriveInfo("C");
            double used = 100.0 * (disk.TotalSize - disk.AvailableFreeSpace) / disk.TotalSize;
            string text = string.Format("Disk {0:0} GB free, memory {1}% free", disk.AvailableFreeSpace / 1e9, 100 - Machine.Memory());
            if (away.Count == 1) text += ", " + away[0] + " offline";
            if (away.Count > 1) text += ", " + away.Count + " machines offline";
            health.Text = text;
            health.Foreground = used >= 85 ? Forge.Scarlet : used >= 75 ? Forge.Brass : Forge.Muted;
        }

        static List<string> Offline()
        {
            var away = new List<string>();
            string tool = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Tailscale\tailscale.exe");
            if (!File.Exists(tool)) return away;
            var p = Process.Start(new ProcessStartInfo(tool, "status") { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true });
            foreach (string line in p.StandardOutput.ReadToEnd().Split('\n'))
            {
                string[] cols = line.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                if (cols.Length > 4 && cols[4].StartsWith("offline")) away.Add(cols[1]);
            }
            p.Dispose();
            return away;
        }
    }

    static class Machine
    {
        static long lastIdle, lastBusy;

        public static int Memory()
        {
            var m = new Native.MEMORYSTATUSEX { dwLength = (uint)System.Runtime.InteropServices.Marshal.SizeOf(typeof(Native.MEMORYSTATUSEX)) };
            Native.GlobalMemoryStatusEx(ref m);
            return (int)m.dwMemoryLoad;
        }

        public static int Cpu()
        {
            long idle, kernel, user;
            Native.GetSystemTimes(out idle, out kernel, out user);
            long busy = kernel + user;                         // Kernel time includes idle time.
            long total = busy - lastBusy, rest = idle - lastIdle;
            lastBusy = busy; lastIdle = idle;
            return total <= 0 ? 0 : (int)Math.Max(0, Math.Min(100, 100 * (total - rest) / total));
        }

        public static int Disk()
        {
            var d = new DriveInfo("C");
            return (int)(100 * (d.TotalSize - d.AvailableFreeSpace) / d.TotalSize);
        }
    }
}
