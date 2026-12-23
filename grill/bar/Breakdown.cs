using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;

namespace CookOS
{
    /// <summary>Parts of a whole, with the headline number in the middle.</summary>
    sealed class Ring : FrameworkElement
    {
        const double Side = 96, Thick = 10, Gap = 2;
        double[] parts = new double[0];
        Brush[] colors = new Brush[0];
        string number = "";

        /// <summary>Each part is a share of 1. Whatever is left shows as the empty track.</summary>
        public void Show(string text, double[] shares, params Brush[] brushes)
        {
            number = text; parts = shares; colors = brushes;
            InvalidateVisual();
        }

        protected override Size MeasureOverride(Size available) { return new Size(Side, Side); }

        protected override void OnRender(DrawingContext d)
        {
            var middle = new Point(Side / 2, Side / 2);
            double r = (Side - Thick) / 2, around = 2 * Math.PI * r, at = 0;
            d.DrawEllipse(null, new Pen(Forge.Raised, Thick), middle, r, r);
            for (int i = 0; i < parts.Length; i++)
            {
                double length = Math.Max(0, Math.Min(parts[i], 1 - at)) * around;
                double from = at * around;
                at += length / around;
                if (length <= Gap) continue;           // Too small to draw. The list beside it still says so.
                double a = (from + Gap / 2) / r, b = (from + length - Gap / 2) / r;
                var arc = new StreamGeometry();
                using (StreamGeometryContext c = arc.Open())
                {
                    c.BeginFigure(On(middle, r, a), false, false);
                    c.ArcTo(On(middle, r, b), new Size(r, r), 0, b - a > Math.PI, SweepDirection.Clockwise, true, false);
                }
                d.DrawGeometry(null, new Pen(Forge.Panel, Thick + 1), arc);   // Cuts the gaps into the track.
                d.DrawGeometry(null, new Pen(colors[i], Thick), arc);
            }
            FormattedText t = Forge.Measure(number, 21, Forge.Ink, FontWeights.SemiBold);
            d.DrawText(t, new Point(middle.X - t.Width / 2, middle.Y - t.Height / 2));
        }

        static Point On(Point c, double r, double angle) { return new Point(c.X + r * Math.Sin(angle), c.Y - r * Math.Cos(angle)); }
    }

    /// <summary>The last three minutes. A second series hangs below the line on the same scale.</summary>
    sealed class History : FrameworkElement
    {
        public const int Seconds = 180;
        readonly List<double> up, down;
        readonly Brush upInk, downInk;
        readonly double limit;                         // 0 fits the scale to the data.
        double pointer = -1;

        /// <summary>How many seconds ago the pointer is, or -1 when it leaves.</summary>
        public event Action<int> Pointed;

        public History(double top, List<double> first, Brush firstInk, List<double> second, Brush secondInk)
        {
            limit = top; up = first; upInk = firstInk; down = second; downInk = secondInk;
            Height = down == null ? 56 : 72;
            MouseMove += delegate(object s, MouseEventArgs e) { Point(e.GetPosition(this).X); };
            MouseLeave += delegate { Point(-1); };
        }

        void Point(double x)
        {
            pointer = x;
            InvalidateVisual();
            if (Pointed != null) Pointed(Ago);
        }

        public int Ago
        {
            get
            {
                if (pointer < 0 || ActualWidth <= 0) return -1;
                int ago = (int)Math.Round((ActualWidth - pointer) / ActualWidth * (Seconds - 1));
                return ago < 0 || ago >= up.Count ? -1 : ago;
            }
        }

        public static double Peak(List<double> of) { return of.Count == 0 ? 0 : of.Skip(Math.Max(0, of.Count - Seconds)).Max(); }

        protected override void OnRender(DrawingContext d)
        {
            double w = ActualWidth, h = ActualHeight, zero = down == null ? h - 1 : h / 2;
            double top = limit > 0 ? limit : Math.Max(1e6, Math.Max(Peak(up), Peak(down)));
            d.DrawRoundedRectangle(Forge.Well, null, new Rect(0, 0, w, h), 6, 6);
            d.PushClip(new RectangleGeometry(new Rect(0, 0, w, h), 6, 6));
            if (down == null) d.DrawRectangle(Forge.Raised, null, new Rect(0, Math.Round(h / 2), w, 1));
            Draw(d, up, upInk, zero, (zero - 4) / top, w);
            if (down != null) Draw(d, down, downInk, zero, -(zero - 4) / top, w);
            d.DrawRectangle(Forge.Line, null, new Rect(0, Math.Round(zero), w, 1));
            int ago = Ago;
            if (ago >= 0)
            {
                double x = w - ago * w / (Seconds - 1);
                d.DrawRectangle(Forge.Muted, null, new Rect(Math.Min(Math.Round(x), w - 1), 0, 1, h));
                Dot(d, up, upInk, ago, x, zero, (zero - 4) / top);
                if (down != null) Dot(d, down, downInk, ago, x, zero, -(zero - 4) / top);
            }
            d.Pop();
        }

        static void Dot(DrawingContext d, List<double> of, Brush ink, int ago, double x, double zero, double scale)
        {
            if (ago < of.Count) d.DrawEllipse(ink, new Pen(Forge.Well, 2), new Point(x, zero - of[of.Count - 1 - ago] * scale), 4, 4);
        }

        static void Draw(DrawingContext d, List<double> of, Brush ink, double zero, double scale, double w)
        {
            int count = Math.Min(of.Count, Seconds);
            if (count < 2) return;
            double step = w / (Seconds - 1);
            var points = Enumerable.Range(0, count).Select(i => new Point(w - (count - 1 - i) * step, zero - of[of.Count - count + i] * scale)).ToList();
            StreamGeometry line = new StreamGeometry(), area = new StreamGeometry();
            using (StreamGeometryContext c = line.Open()) { c.BeginFigure(points[0], false, false); c.PolyLineTo(points.Skip(1).ToList(), true, true); }
            using (StreamGeometryContext c = area.Open())
            {
                c.BeginFigure(new Point(points[0].X, zero), true, true);
                c.PolyLineTo(points, false, false);
                c.LineTo(new Point(w, zero), false, false);
            }
            d.PushOpacity(0.16);
            d.DrawGeometry(ink, null, area);
            d.Pop();
            d.DrawGeometry(null, new Pen(ink, 1.5) { LineJoin = PenLineJoin.Round }, line);
        }
    }

    /// <summary>One column for each processor thread.</summary>
    sealed class CoreColumns : FrameworkElement
    {
        double[] cores = new double[0];
        double pointer = -1;
        public event Action Pointed;

        public CoreColumns()
        {
            Height = 34;
            MouseMove += delegate(object s, MouseEventArgs e) { Point(e.GetPosition(this).X); };
            MouseLeave += delegate { Point(-1); };
        }

        void Point(double x) { pointer = x; InvalidateVisual(); if (Pointed != null) Pointed(); }

        public void Show(double[] now) { cores = now; InvalidateVisual(); }

        public int Under { get { return pointer < 0 || cores.Length == 0 ? -1 : Math.Min(cores.Length - 1, (int)(pointer / ActualWidth * cores.Length)); } }

        protected override void OnRender(DrawingContext d)
        {
            d.DrawRectangle(Forge.Clear, null, new Rect(RenderSize));
            if (cores.Length == 0) return;
            double gap = cores.Length > 32 ? 1 : 3, wide = Math.Min(24, (ActualWidth + gap) / cores.Length - gap), slot = (ActualWidth + gap) / cores.Length;
            for (int i = 0; i < cores.Length; i++)
            {
                var box = new Rect(i * slot, 0, wide, ActualHeight);
                d.PushClip(new RectangleGeometry(box, 3, 3));
                d.DrawRectangle(i == Under ? Forge.Line : Forge.Raised, null, box);
                double tall = Math.Max(1, cores[i] / 100 * ActualHeight);
                d.DrawRectangle(Forge.Cobalt, null, new Rect(box.X, ActualHeight - tall, wide, tall));
                d.Pop();
            }
        }
    }

    /// <summary>What Stats shows on the Counter: a panel under CPU, GPU, MEM or SSD with the full story behind the number.</summary>
    sealed class Breakdown : Window
    {
        public Action<string> Open;                    // "tasks" or "disk"

        const int Rows = 5;
        static readonly Brush Slate = Forge.Hex("#5F6B7C");
        readonly Meter meter;
        readonly List<Action> live = new List<Action>();
        StackPanel stack;
        Detail detail;
        Drive drive;
        string processor;
        int kind;
        bool looking;
        DateTime hidden = DateTime.MinValue;

        public Breakdown(Meter from)
        {
            meter = from;
            Title = "CookOS breakdown";
            Forge.Chromeless(this, true);
            SizeToContent = SizeToContent.WidthAndHeight;
            Deactivated += delegate { Dismiss(); };
            PreviewKeyDown += delegate(object s, KeyEventArgs e) { if (e.Key == Key.Escape) Dismiss(); };
        }

        public void Dismiss() { if (IsVisible) { Hide(); hidden = DateTime.UtcNow; } }

        /// <summary>Opens under one of the four numbers. Clicking another number moves it there.</summary>
        public void Toggle(FrameworkElement under, System.Drawing.Rectangle screen, int which)
        {
            // The click that closes the panel can also land on the bar. Do not reopen it.
            bool same = which == kind && (IsVisible || DateTime.UtcNow - hidden < TimeSpan.FromMilliseconds(250));
            if (same) { Dismiss(); return; }
            var content = Build(which);
            content.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            double scale = Bar.Scale, width = content.DesiredSize.Width;
            Point at = under.PointToScreen(new Point(under.ActualWidth / 2, 0));
            Content = content;
            Left = Math.Min(at.X / scale - width / 2, screen.Right / scale - width - 8);
            Top = screen.Top / scale + Bar.Thick + 6;
            Show();
            Activate();
            First();
        }

        /// <summary>App speeds need two readings, so take them close together when the panel opens.</summary>
        async void First()
        {
            await Look();
            await Task.Delay(400);
            await Look();
            if (kind != 3 || drive != null) return;
            drive = await Task.Run(() => meter.LookAtDrive());
            Update();
        }

        /// <summary>Called every second.</summary>
        public async void Tick() { if (IsVisible) { Update(); await Look(); } }

        async Task Look()
        {
            if (looking || !IsVisible) return;
            looking = true;
            try { detail = await Task.Run(() => meter.Look(kind == 1)); }
            finally { looking = false; }
            Update();
        }

        /// <summary>Sample numbers for the preview pictures.</summary>
        public void Pretend(Detail d, Drive v) { detail = d; drive = v; }

        void Update() { foreach (Action a in live) a(); }

        public FrameworkElement Build(int which)
        {
            kind = which;
            live.Clear();
            stack = new StackPanel { Width = 288 };
            Typography.SetNumeralAlignment(stack, FontNumeralAlignment.Tabular);
            if (kind == 0) Processor();
            else if (kind == 1) Card();
            else if (kind == 2) Memory();
            else Disk();
            Update();
            return new Border
            {
                Child = stack, Padding = new Thickness(16), CornerRadius = new CornerRadius(14), Background = Forge.Panel,
                BorderBrush = Forge.Line, BorderThickness = new Thickness(1)
            };
        }

        void Processor()
        {
            if (processor == null) processor = Meter.Processor();
            Heading("CPU", () => processor, "Task Manager", "tasks");

            var ring = new Ring();
            live.Add(delegate { ring.Show(Percent(Last(meter.Cpu)), new[] { meter.User / 100, meter.Kernel / 100 }, Forge.Cobalt, Forge.Cyan); });
            Beside(ring,
                Part("User", Forge.Cobalt, () => Tenth(meter.User)),
                Part("System", Forge.Cyan, () => Tenth(meter.Kernel)),
                Part("Idle", Forge.Raised, () => Tenth(100 - meter.User - meter.Kernel)));

            var chart = new History(100, meter.Cpu, Forge.Cobalt, null, null);
            Section("Last 3 minutes", chart, ago => ago < 0 ? "Peak " + Percent(History.Peak(meter.Cpu)) : Ago(ago) + Percent(Back(meter.Cpu, ago)));

            var cores = new CoreColumns();
            TextBlock said = Caption("Threads");
            stack.Children.Add(cores);
            Action say = delegate
            {
                int i = cores.Under;
                said.Text = meter.Cores.Length == 0 ? "" : i < 0 ? "Busiest " + Percent(meter.Cores.Max()) : "Thread " + (i + 1) + "  " + Percent(meter.Cores[i]);
            };
            cores.Pointed += say;
            live.Add(delegate { cores.Show(meter.Cores); say(); });

            Caption("Details");
            Row("Clock speed", () => detail == null ? "–" : detail.Clock.ToString("0.00") + " GHz");
            Row("Average over 1, 5, 15 min", () => string.Join("  ", new[] { 60, 300, 900 }.Select(n => Meter.Average(meter.Cpu, n)).Select(a => a == null ? "–" : Percent(a.Value))));
            Row("Processes, threads", () => detail == null ? "–" : detail.Processes.ToString("N0") + ", " + detail.Threads.ToString("N0"));
            Row("Up for", () => Span(TimeSpan.FromMilliseconds(Native.GetTickCount64())));

            Caption("Top apps");
            TopApps(() => detail == null || !detail.Rates ? null : detail.TopCpu, a => Tenth(a.Cpu), null);
        }

        void Card()
        {
            Graphics g = meter.Card;
            Heading("GPU", () => g.Name, "Task Manager", "tasks");

            var ring = new Ring();
            live.Add(delegate { ring.Show(Percent(Last(meter.Gpu)), new[] { Last(meter.Gpu) / 100 }, Forge.Cobalt); });
            Func<Func<string>, Func<string>> read = say => () => g.Heat == 0 ? "–" : say();    // Nothing read yet.
            Beside(ring,
                Part("Temperature", null, read(() => g.Heat + " °C")),
                Part("Power", null, read(() => g.Watts.ToString("0") + " of " + g.WattLimit.ToString("0") + " W")),
                Part("Fan", null, read(() => g.Fan + "%")),
                Part("Clock speed", null, read(() => g.Clock.ToString("0.00") + " GHz")));

            var chart = new History(100, meter.Gpu, Forge.Cobalt, null, null);
            Section("Load, last 3 minutes", chart, ago => ago < 0 ? "Peak " + Percent(History.Peak(meter.Gpu)) : Ago(ago) + Percent(Back(meter.Gpu, ago)));
            var memory = new History(100, meter.GpuMemory, Forge.Violet, null, null);
            Section("Video memory", memory, ago => ago < 0 ? Size(g.Used) + " of " + Size(g.Total)
                                                 : Ago(ago) + Size((long)(Back(meter.GpuMemory, ago) / 100 * g.Total)));

            Caption("Details");
            Row("Video encode, decode", read(() => g.Encode + "%, " + g.Decode + "%"));
            Row("Average over 1, 5, 15 min", () => string.Join("  ", new[] { 60, 300, 900 }.Select(n => Meter.Average(meter.Gpu, n)).Select(a => a == null ? "–" : Percent(a.Value))));
            Row("Driver", () => g.Driver);

            Caption("Top apps").Text = "Load / memory";
            TopApps(() => detail == null || !detail.GpuRates ? null : detail.TopGpu, a => Percent(a.Gpu) + " / " + Size(a.GpuMemory), null);
        }

        void Memory()
        {
            Heading("Memory", () => detail == null ? "" : Size(detail.Total) + " installed", "Task Manager", "tasks");

            var ring = new Ring();
            live.Add(delegate
            {
                double all = detail == null ? 1 : detail.Total;
                ring.Show(Percent(Last(meter.Memory)), detail == null ? new double[0] : new[] { detail.Apps / all, detail.System / all, detail.Compressed / all, detail.Cached / all },
                          Forge.Cobalt, Forge.Cyan, Forge.Violet, Slate);
            });
            Beside(ring,
                Part("Apps", Forge.Cobalt, () => Size(d => d.Apps)),
                Part("System and shared", Forge.Cyan, () => Size(d => d.System)),
                Part("Compressed", Forge.Violet, () => Size(d => d.Compressed)),
                Part("Cached", Slate, () => Size(d => d.Cached)),
                Part("Free", Forge.Raised, () => Size(d => d.Free)));

            var chart = new History(100, meter.Memory, Forge.Cobalt, null, null);
            Section("Last 3 minutes", chart, ago => ago < 0 ? "Peak " + Percent(History.Peak(meter.Memory)) : Ago(ago) + Percent(Back(meter.Memory, ago)));

            Caption("Details");
            Row("In use", () => detail == null ? "–" : Size(detail.Used) + " of " + Size(detail.Total));
            Row("Committed", () => detail == null ? "–" : Size(detail.Committed) + " of " + Size(detail.CommitLimit));
            Row("Page file", () => detail == null ? "–" : detail.PageFile == 0 ? "Off" : Size(detail.PageFileUsed) + " of " + Size(detail.PageFile));

            Caption("Top apps");
            TopApps(() => detail == null ? null : detail.TopMemory, a => Size(a.Memory), null);
        }

        void Disk()
        {
            Heading("SSD", () => drive == null ? "" : drive.Model, "Disk map", "disk");
            var c = new DriveInfo("C");

            var ring = new Ring();
            live.Add(delegate
            {
                double used = 1 - (double)c.AvailableFreeSpace / c.TotalSize;
                int shown = Machine.Disk();
                ring.Show(shown + "%", new[] { used }, shown >= 85 ? Forge.Scarlet : shown >= 75 ? Forge.Brass : Forge.Cobalt);
            });
            Beside(ring,
                Part("Used", null, () => Bytes(c.TotalSize - c.AvailableFreeSpace)),
                Part("Free", null, () => Bytes(c.AvailableFreeSpace)),
                Part("Total", null, () => Bytes(c.TotalSize)));
            foreach (DriveInfo other in DriveInfo.GetDrives().Where(d => d.DriveType == DriveType.Fixed && d.IsReady && !d.Name.StartsWith("C")))
            {
                DriveInfo o = other;
                Row(o.Name.TrimEnd('\\') + " " + o.VolumeLabel, () => o.IsReady ? Bytes(o.AvailableFreeSpace) + " free of " + Bytes(o.TotalSize) : "Removed");
            }

            var chart = new History(0, meter.Read, Forge.Cobalt, meter.Write, Forge.Cyan);
            Section("Last 3 minutes", chart, ago => ago < 0 ? "Peak " + Speed(Math.Max(History.Peak(meter.Read), History.Peak(meter.Write))) : Ago(ago).TrimEnd());
            Func<List<double>, string> at = of => Speed(chart.Ago < 0 ? Last(of) : Back(of, chart.Ago));
            UIElement read = Part("Read", Forge.Cobalt, () => at(meter.Read)), write = Part("Write", Forge.Cyan, () => at(meter.Write));
            var legend = new Grid { Margin = new Thickness(0, 6, 0, 0) };
            for (int i = 0; i < 3; i++) legend.ColumnDefinitions.Add(new ColumnDefinition { Width = i == 1 ? new GridLength(20) : new GridLength(1, GridUnitType.Star) });
            Grid.SetColumn(write, 2);
            legend.Children.Add(read);
            legend.Children.Add(write);
            stack.Children.Add(legend);
            chart.Pointed += delegate { Update(); };

            Caption("Details");
            Row("Busy", () => Percent(meter.Busy));
            Row("Read since startup", () => Bytes(meter.TotalRead));
            Row("Written since startup", () => Bytes(meter.TotalWritten));
            Row("Health", () => drive == null ? "–" : drive.Health);

            Caption("Top apps").Text = "Read / write";
            TopApps(() => detail == null || !detail.Rates ? null : detail.TopDisk, a => Speed(a.Read) + " / " + Speed(a.Write), "No app is using files");
        }

        // The pieces every panel is made of. Each one keeps itself up to date.

        void Heading(string title, Func<string> about, string link, string opens)
        {
            var row = new DockPanel { Margin = new Thickness(0, 0, 0, 14) };
            Border go = ControlCenter.Link(link, Forge.Steel, delegate { Dismiss(); Open(opens); });
            go.Margin = new Thickness(10, 0, 0, 0);
            DockPanel.SetDock(go, Dock.Right);
            row.Children.Add(go);
            row.Children.Add(Forge.Text(title, 13.5, Forge.Ink, true));
            TextBlock small = Forge.Text("", 11.5, Forge.Muted, false);
            small.Margin = new Thickness(8, 1, 0, 0);
            row.Children.Add(small);
            stack.Children.Add(row);
            live.Add(delegate { small.Text = about(); });
        }

        void Beside(Ring ring, params UIElement[] parts)
        {
            var list = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(20, 0, 0, 0) };
            foreach (UIElement p in parts) list.Children.Add(p);
            var row = new DockPanel();
            DockPanel.SetDock(ring, Dock.Left);
            row.Children.Add(ring);
            row.Children.Add(list);
            stack.Children.Add(row);
        }

        UIElement Part(string name, Brush color, Func<string> value)
        {
            var row = Line(name, value);
            if (color == null) return row;
            var dot = new Border { Width = 8, Height = 8, CornerRadius = new CornerRadius(2), Background = color, Margin = new Thickness(0, 1, 7, 0) };
            DockPanel.SetDock(dot, Dock.Left);
            row.Children.Insert(0, dot);
            return row;
        }

        void Row(string name, Func<string> value) { stack.Children.Add(Line(name, value)); }

        DockPanel Line(string name, Func<string> value)
        {
            var row = new DockPanel { Height = 19 };
            TextBlock right = Forge.Text("", 12, Forge.Ink, false);
            DockPanel.SetDock(right, Dock.Right);
            row.Children.Add(right);
            row.Children.Add(Forge.Text(name, 12, Forge.Muted, false));
            live.Add(delegate { right.Text = value(); });
            return row;
        }

        /// <summary>A small heading. Returns the quiet text at its right end.</summary>
        TextBlock Caption(string text)
        {
            var row = new DockPanel { Margin = new Thickness(0, 14, 0, 5) };
            TextBlock right = Forge.Text("", 11.5, Forge.Muted, false);
            DockPanel.SetDock(right, Dock.Right);
            row.Children.Add(right);
            row.Children.Add(Forge.Text(text, 11.5, Forge.Steel, true));
            stack.Children.Add(row);
            return right;
        }

        void Section(string title, History chart, Func<int, string> say)
        {
            TextBlock said = Caption(title);
            stack.Children.Add(chart);
            chart.Pointed += ago => said.Text = say(ago);
            live.Add(delegate { chart.InvalidateVisual(); said.Text = say(chart.Ago); });
        }

        /// <summary>Always five rows tall, so the panel does not jump as apps come and go.</summary>
        void TopApps(Func<List<AppUse>> from, Func<AppUse, string> value, string none)
        {
            var icons = new Image[Rows];
            var gears = new TextBlock[Rows];               // For parts of Windows that have no icon.
            var names = new TextBlock[Rows];
            var values = new TextBlock[Rows];
            for (int i = 0; i < Rows; i++)
            {
                icons[i] = new Image { Width = 16, Height = 16 };
                gears[i] = Forge.Icon("\uE713", 14, Forge.Muted);
                gears[i].HorizontalAlignment = HorizontalAlignment.Center;
                var picture = new Grid { Width = 16, Margin = new Thickness(0, 0, 8, 0) };
                picture.Children.Add(icons[i]);
                picture.Children.Add(gears[i]);
                RenderOptions.SetBitmapScalingMode(icons[i], BitmapScalingMode.HighQuality);
                names[i] = Forge.Text("", 12, Forge.Ink, false);
                values[i] = Forge.Text("", 12, Forge.Ink, false);
                values[i].Margin = new Thickness(8, 0, 0, 0);
                var row = new DockPanel { Height = 22 };
                DockPanel.SetDock(picture, Dock.Left);
                DockPanel.SetDock(values[i], Dock.Right);
                row.Children.Add(picture);
                row.Children.Add(values[i]);
                row.Children.Add(names[i]);
                stack.Children.Add(row);
            }
            live.Add(delegate
            {
                List<AppUse> top = from();
                for (int i = 0; i < Rows; i++)
                {
                    AppUse a = top != null && i < top.Count ? top[i] : null;
                    icons[i].Source = a == null ? null : a.Icon;
                    gears[i].Visibility = a != null && a.Icon == null ? Visibility.Visible : Visibility.Collapsed;
                    ((Grid)icons[i].Parent).Visibility = a == null ? Visibility.Collapsed : Visibility.Visible;
                    names[i].Text = a != null ? a.Name : i > 0 ? "" : top == null ? "Measuring…" : top.Count == 0 ? none ?? "Nothing busy" : "";
                    names[i].Foreground = a == null ? Forge.Muted : Forge.Ink;
                    values[i].Text = a == null ? "" : value(a);
                }
            });
        }

        string Size(Func<Detail, long> of) { return detail == null ? "–" : Size(of(detail)); }

        static double Last(List<double> of) { return of.Count == 0 ? 0 : of[of.Count - 1]; }
        static double Back(List<double> of, int ago) { return ago < of.Count ? of[of.Count - 1 - ago] : 0; }
        static string Ago(int seconds) { return seconds == 0 ? "Now  " : seconds < 60 ? seconds + "s ago  " : seconds / 60 + "m " + seconds % 60 + "s ago  "; }
        static string Tenth(double v) { return v.ToString("0.0") + "%"; }
        static string Percent(double v) { return Math.Round(v).ToString("0") + "%"; }

        /// <summary>Memory, counted in 1024s the way it is sold.</summary>
        static string Size(long bytes)
        {
            double g = bytes / 1073741824.0;
            return g >= 0.995 ? g.ToString("0.0") + " GB" : (bytes / 1048576.0).ToString("0") + " MB";
        }

        /// <summary>Disk space, counted in 1000s like the rest of CookOS.</summary>
        static string Bytes(long bytes)
        {
            return bytes >= 1e12 ? (bytes / 1e12).ToString("0.00") + " TB" : bytes >= 99.5e9 ? (bytes / 1e9).ToString("0") + " GB"
                 : bytes >= 1e9 ? (bytes / 1e9).ToString("0.0") + " GB" : (bytes / 1e6).ToString("0") + " MB";
        }

        static string Speed(double rate)
        {
            return rate >= 1e9 ? (rate / 1e9).ToString("0.0") + " GB/s" : rate >= 99.5e6 ? (rate / 1e6).ToString("0") + " MB/s"
                 : rate >= 1e6 ? (rate / 1e6).ToString("0.0") + " MB/s" : (rate / 1e3).ToString("0") + " KB/s";
        }

        static string Span(TimeSpan t)
        {
            return t.Days > 0 ? t.Days + "d " + t.Hours + "h" : t.Hours > 0 ? t.Hours + "h " + t.Minutes + "m" : t.Minutes + "m";
        }
    }
}
