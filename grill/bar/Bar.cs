using System;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace CookOS
{
    /// <summary>The nine numbers. Each keeps a fixed slot so the bar stays still as focus moves.</summary>
    sealed class Indicator : FrameworkElement
    {
        const double Slot = 16, High = 20;
        public static readonly DependencyProperty BlockProperty = DependencyProperty.Register(
            "Block", typeof(double), typeof(Indicator),
            new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.AffectsRender));

        Snapshot state = new Snapshot();
        bool recording, compact, plain, active;
        int shown = 1, screen;
        readonly double labelWidth = Forge.Names.Max(n => Forge.Measure(n, 12, Forge.Steel, FontWeights.Medium).Width);

        /// <summary>Shows one screen's workspace. The block is red only on the screen you are working on.</summary>
        public void Show(Snapshot next, bool isRecording, int onScreen)
        {
            bool resize = compact != Settings.Get("compact") || recording != isRecording;
            state = next;
            screen = onScreen;
            shown = next.On(onScreen);
            active = shown == next.Current;
            recording = isRecording;
            compact = Settings.Get("compact");
            plain = Settings.Get("plain");
            double end = shown - 1;
            if (compact || Forge.Still) { BeginAnimation(BlockProperty, null); SetValue(BlockProperty, end); }
            else BeginAnimation(BlockProperty, new DoubleAnimation(end, TimeSpan.FromMilliseconds(150))
            { EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut } });
            if (resize) InvalidateMeasure();
            InvalidateVisual();
        }

        double Offset { get { return (recording ? 14 : 0) + Math.Ceiling(labelWidth) + 12; } }

        protected override Size MeasureOverride(Size available)
        {
            return new Size(Offset + 20 + (compact ? 0 : Slot * 8), High);
        }

        protected override void OnRender(DrawingContext d)
        {
            d.DrawRectangle(Forge.Clear, null, new Rect(RenderSize));
            if (recording) d.DrawEllipse(Forge.Scarlet, null, new Point(6, High / 2), 4, 4);

            FormattedText label = Forge.Measure(Forge.Names[shown - 1], 12, !active ? Forge.Muted : plain ? Forge.Ink : Forge.Steel, FontWeights.Medium);
            d.DrawText(label, new Point((recording ? 14 : 0) + Math.Ceiling(labelWidth) - label.Width, (High - label.Height) / 2));

            d.DrawRoundedRectangle(plain || !active ? Forge.Line : Forge.Scarlet, null, Around(compact ? 0 : (double)GetValue(BlockProperty)), 5, 5);

            foreach (int n in compact ? new[] { shown } : Enumerable.Range(1, 9))
            {
                double x = Offset + 10 + (compact ? 0 : Slot * (n - 1));
                bool selected = n == shown;
                Space space;
                bool used = state.Spaces.TryGetValue(n, out space) && space.Tiles.Count > 0;
                if (!selected && !used) { d.DrawEllipse(Forge.Muted, null, new Point(x, High / 2), 1.5, 1.5); continue; }
                FormattedText digit = Forge.Measure(n.ToString(), 12, selected && active ? Forge.White : selected || space.Screen == screen ? Forge.Ink : Forge.Muted,
                                                    selected ? FontWeights.Bold : FontWeights.Medium);
                d.DrawText(digit, new Point(x - digit.Width / 2, (High - digit.Height) / 2));
            }
        }

        Rect Around(double slot) { return new Rect(Offset + 2 + Slot * slot, 1, 16, 18); }
    }

    /// <summary>The strip across the top of one monitor. Windows keeps other windows below it.</summary>
    sealed class Bar : Window
    {
        public const int Thick = 28;
        const uint New = 0, Remove = 1, QueryPos = 2, SetPos = 3;
        static readonly uint message = Native.RegisterWindowMessage("CookOSBar");

        public readonly Indicator Indicator = new Indicator { VerticalAlignment = VerticalAlignment.Center };
        readonly System.Drawing.Rectangle screen;
        readonly TextBlock app = Forge.Text("", 12.5, Forge.Ink, true);
        readonly TextBlock clock = Forge.Text("", 12.5, Forge.Ink, false);
        readonly TextBlock[] stats = new TextBlock[4];
        Border card;
        IntPtr handle;
        bool docked;

        public event Action<Bar> Clicked;
        public event Action<Bar, FrameworkElement, int> StatClicked;

        public Bar(System.Drawing.Rectangle where)
        {
            screen = where;
            Title = "CookOS";
            Forge.Chromeless(this, false);
            Content = Build();
            Place(where.Left, where.Top, where.Width);
            SourceInitialized += delegate { Dock(); };
            Closed += delegate { Undock(); };
        }

        public System.Drawing.Rectangle Screen { get { return screen; } }

        public UIElement Build()
        {
            var left = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(12, 0, 0, 0) };
            left.Children.Add(Mark(17));
            app.Margin = new Thickness(10, 0, 0, 1);
            left.Children.Add(app);

            var right = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            Border spaces = Forge.Button(Indicator, delegate { if (Clicked != null) Clicked(this); });
            right.Children.Add(spaces);
            string[] names = { "CPU", "GPU", "MEM", "SSD" };
            for (int i = 0; i < stats.Length; i++)
            {
                stats[i] = Forge.Text("–", 11, Forge.Ink, false);
                stats[i].HorizontalAlignment = HorizontalAlignment.Center;
                stats[i].Margin = new Thickness(0, -2, 0, 0);
                TextBlock name = Forge.Text(names[i], 7.5, Forge.Muted, true);
                name.HorizontalAlignment = HorizontalAlignment.Center;
                var pair = new StackPanel { Width = 34, VerticalAlignment = VerticalAlignment.Center };
                pair.Children.Add(name);
                pair.Children.Add(stats[i]);
                int which = i;
                Border button = null;
                button = Forge.Button(pair, delegate { if (StatClicked != null) StatClicked(this, button, which); });
                button.Margin = new Thickness(i == 0 ? 14 : 0, 2, 0, 2);
                button.CornerRadius = new CornerRadius(5);
                button.MouseEnter += delegate { button.Background = Forge.Raised; };
                button.MouseLeave += delegate { button.Background = Forge.Clear; };
                if (i == 1) card = button;
                right.Children.Add(button);
            }
            clock.Margin = new Thickness(12, 0, 14, 1);
            right.Children.Add(clock);

            // Mostly clear, like the menu bar on the Counter. The top of the wallpaper is calm to keep the text readable.
            var grid = new Grid { Background = Forge.Hex("#40101215"), Height = Thick };
            grid.Children.Add(left);
            grid.Children.Add(right);
            Tick(DateTime.Now);
            return grid;
        }

        public void Tick(DateTime now) { clock.Text = now.ToString("ddd MMM d   h:mm:ss tt", System.Globalization.CultureInfo.InvariantCulture); }
        public void ShowApp(string name, bool active) { app.Text = name; app.Foreground = active ? Forge.Ink : Forge.Muted; }
        /// <summary>No card means no GPU number.</summary>
        public void ShowStats(int cpu, int? gpu, int memory, int disk)
        {
            int[] all = { cpu, gpu ?? 0, memory, disk };
            int[] warn = { 101, 101, 85, 75 }, bad = { 101, 101, 95, 85 };
            card.Visibility = gpu == null ? Visibility.Collapsed : Visibility.Visible;
            for (int i = 0; i < all.Length; i++)
            {
                stats[i].Text = all[i] + "%";
                stats[i].Foreground = all[i] >= bad[i] ? Forge.Scarlet : all[i] >= warn[i] ? Forge.Brass : Forge.Ink;
            }
        }

        /// <summary>The hat from brand/logos/hewillcook-mark-bare.svg.</summary>
        public static UIElement Mark(double size)
        {
            var cut = new GeometryGroup();
            var pen = new Pen(Brushes.Black, 3.3) { StartLineCap = PenLineCap.Square, EndLineCap = PenLineCap.Square };
            Geometry w = Geometry.Parse("M 17.2 24 L 20.6 35.8 L 24.7 27.3 L 28.8 35.8 L 32.2 24").GetWidenedPathGeometry(pen);
            Geometry c = Geometry.Parse("M 46.5 26.1 A 5.8 5.8 0 1 0 46.5 34.1").GetWidenedPathGeometry(new Pen(Brushes.Black, 3.3));
            Geometry dome = Geometry.Parse("M 13 40.2 L 13 29.5 A 8.5 8.5 0 1 1 22.5 15.5 A 10 10 0 0 1 41.5 15.5 A 8.5 8.5 0 1 1 51 29.5 L 51 40.2 Z");
            dome = Geometry.Combine(Geometry.Combine(dome, w, GeometryCombineMode.Exclude, null), c, GeometryCombineMode.Exclude, null);
            var g = new DrawingGroup();
            g.Children.Add(new GeometryDrawing(Forge.Ink, null, dome));
            g.Children.Add(new GeometryDrawing(Forge.Steel, null, new RectangleGeometry(new Rect(13, 42.8, 38, 2.4), 1, 1)));
            g.Children.Add(new GeometryDrawing(Forge.Scarlet, null, new RectangleGeometry(new Rect(13, 47.2, 27, 5.4), 1.2, 1.2)));
            g.Children.Add(new GeometryDrawing(Forge.Cobalt, null, new RectangleGeometry(new Rect(42.5, 47.2, 8.5, 5.4), 1.2, 1.2)));
            return new Image { Source = new DrawingImage(g), Width = size, Height = size, VerticalAlignment = VerticalAlignment.Center };
        }

        void Place(double x, double y, double width)
        {
            double scale = Scale;
            Left = x / scale; Top = y / scale; Width = width / scale; Height = Thick;
        }

        public static double Scale
        {
            get { using (var g = System.Drawing.Graphics.FromHwnd(IntPtr.Zero)) return g.DpiX / 96.0; }
        }

        Native.APPBARDATA Data()
        {
            int thick = (int)Math.Round(Thick * Scale);
            return new Native.APPBARDATA
            {
                cbSize = Marshal.SizeOf(typeof(Native.APPBARDATA)), hWnd = handle, uCallbackMessage = message, uEdge = 1,
                rc = new Native.RECT { Left = screen.Left, Top = screen.Top, Right = screen.Right, Bottom = screen.Top + thick }
            };
        }

        void Dock()
        {
            handle = new WindowInteropHelper(this).Handle;
            HwndSource.FromHwnd(handle).AddHook(Hook);
            Native.APPBARDATA d = Data();
            Native.SHAppBarMessage(New, ref d);
            docked = true;
            Native.SHAppBarMessage(QueryPos, ref d);
            d.rc.Bottom = d.rc.Top + (int)Math.Round(Thick * Scale);
            Native.SHAppBarMessage(SetPos, ref d);
            Place(d.rc.Left, d.rc.Top, d.rc.Right - d.rc.Left);
        }

        void Undock()
        {
            if (!docked) return;
            docked = false;
            Native.APPBARDATA d = Data();
            Native.SHAppBarMessage(Remove, ref d);
        }

        IntPtr Hook(IntPtr h, int msg, IntPtr w, IntPtr l, ref bool handled)
        {
            // Windows says when an app such as a video goes fullscreen. Step behind it.
            if (msg == message && w.ToInt64() == 2)
            {
                bool covered = l != IntPtr.Zero;
                Native.SetWindowPos(handle, new IntPtr(covered ? 1 : -1), 0, 0, 0, 0, 0x13);
            }
            return IntPtr.Zero;
        }
    }
}
