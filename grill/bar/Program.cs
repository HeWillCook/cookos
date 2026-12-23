using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace CookOS
{
    /// <summary>
    /// Runs the CookOS desktop on the Grill. It starts GlazeWM, draws the bar and quits everything
    /// when a game opens, because anti-cheat should never find a keyboard hook or overlay running.
    /// </summary>
    sealed class Program : Application
    {
        const string StopName = @"Local\CookOS.Grill.Stop", OneName = @"Local\CookOS.Grill.One";

        [STAThread]
        static int Main(string[] args)
        {
            string flag = args.Length > 0 ? args[0] : "";
            if (flag == "--stop") return Stop();
            if (flag == "--game") { string g = new Games().Running(); if (g != null) Console.WriteLine(g); return g == null ? 0 : 1; }
            if (flag == "--preview") return Preview(args[1]);
            if (flag != "--run" || args.Length < 3) { Console.WriteLine("CookBar --run <glazewm.exe> <cookos folder> | --stop | --game"); return 2; }

            bool first;
            using (var one = new Mutex(true, OneName, out first))
            {
                if (!first) return 0;
                AppDomain.CurrentDomain.UnhandledException += delegate(object s, UnhandledExceptionEventArgs e) { Settings.Log("Crash: " + e.ExceptionObject); Taskbar.Restore(); };
                return new Program(args[1], args[2]).Run();
            }
        }

        static int Stop()
        {
            EventWaitHandle stop;
            if (!EventWaitHandle.TryOpenExisting(StopName, out stop)) { Taskbar.Restore(); return 1; }   // Tidies up after a crash.
            stop.Set();
            return 0;
        }

        readonly string glazePath, root;
        readonly Games games = new Games();
        readonly List<Bar> bars = new List<Bar>();
        readonly EventWaitHandle stop = new EventWaitHandle(false, EventResetMode.AutoReset, StopName);
        Glaze glaze;
        Process wm;
        ControlCenter center;
        Meter meter;
        Breakdown breakdown;
        Shortcuts keys;
        Voice voice;
        Snapshot state = new Snapshot();
        IntPtr job;
        int refreshes;
        bool closing;

        Program(string glazewm, string folder)
        {
            glazePath = glazewm;
            root = folder;
            ShutdownMode = ShutdownMode.OnExplicitShutdown;
            Startup += delegate { Begin(); };
        }

        async void Begin()
        {
            string game = await Task.Run(() => games.Running());
            if (game != null) { Settings.Log("Did not start: " + game + " is running"); Shutdown(3); return; }

            StartGlaze();
            glaze = new Glaze();
            bool connected = false;
            for (int i = 0; i < 40 && !connected; i++)
            {
                connected = await glaze.Connect();
                if (connected) break;
                glaze = new Glaze();                       // A failed socket cannot be reused.
                await Task.Delay(250);
            }
            if (!connected) { Settings.Log("GlazeWM did not answer"); End("no window manager"); return; }

            Taskbar.Hide();
            voice = new Voice();
            voice.Changed += Render;
            keys = new Shortcuts();
            center = new ControlCenter { Go = n => glaze.Do("focus --workspace " + n), Open = Open, Changed = Render,
                                         ToggleVoice = () => voice.Toggle(Here()) };
            meter = new Meter();
            breakdown = new Breakdown(meter) { Open = Open };
            BuildBars();
            glaze.Event += delegate(string name, Dictionary<string, object> data) { Dispatcher.InvokeAsync(() => On(name, data)); };
            glaze.Closed += delegate { Dispatcher.InvokeAsync(() => End("GlazeWM closed")); };
            Microsoft.Win32.SystemEvents.DisplaySettingsChanged += delegate { Dispatcher.InvokeAsync(() => BuildBars()); };
            SessionEnding += delegate { End("signing out"); };

            var clock = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
            int ticks = 0;
            clock.Tick += delegate
            {
                foreach (Bar b in bars) b.Tick(DateTime.Now);
                meter.Tick();
                breakdown.Tick();
                // The bar moves every three seconds, or along with an open breakdown so the two agree.
                if (ticks++ % 3 != 0 && !breakdown.IsVisible) return;
                Func<List<double>, int> now = of => (int)Math.Round(Meter.Average(of, breakdown.IsVisible ? 1 : 3) ?? Meter.Average(of, 1) ?? 0);
                int cpu = now(meter.Cpu);
                int? gpu = meter.HasCard ? now(meter.Gpu) : (int?)null;
                int memory = Machine.Memory(), disk = Machine.Disk();
                foreach (Bar b in bars) b.ShowStats(cpu, gpu, memory, disk);
            };
            clock.Start();

            var guard = new Thread(Guard) { IsBackground = true, Name = "games" };
            guard.Start();
            Settings.Log("Started. Watching for " + games.Known + " game programs");
            Refresh();
        }

        /// <summary>Checks once a second. Also waits here for `cook stop`.</summary>
        void Guard()
        {
            while (!closing)
            {
                if (stop.WaitOne(1000)) { Dispatcher.InvokeAsync(() => End("cook stop")); return; }
                string game = games.Running();
                if (game == null) continue;
                Dispatcher.InvokeAsync(() => End(game, true));
                return;
            }
        }

        void StartGlaze()
        {
            if (Process.GetProcessesByName("glazewm").Length > 0) return;
            // Its manifest asks for uiAccess, which Windows only grants to a shell launch.
            wm = Process.Start(new ProcessStartInfo(glazePath, "start --config=\"" + Path.Combine(root, @"grill\glazewm.yaml") + "\"")
                { UseShellExecute = true, WindowStyle = ProcessWindowStyle.Hidden });
            // If the bar ever dies, GlazeWM goes with it and its own watcher puts the windows back.
            job = Native.CreateJobObject(IntPtr.Zero, null);
            var limits = new Native.JOBLIMITS { LimitFlags = 0x2000 | 0x1000 };
            Native.SetInformationJobObject(job, 9, ref limits, Marshal.SizeOf(typeof(Native.JOBLIMITS)));
            try { if (!Native.AssignProcessToJobObject(job, wm.Handle)) Settings.Log("GlazeWM is not tied to the bar"); }
            catch (System.ComponentModel.Win32Exception e) { Settings.Log("GlazeWM is not tied to the bar: " + e.Message); }
        }

        async void End(string why, bool game = false)
        {
            if (closing) return;
            closing = true;
            Settings.Log("Stopped: " + why);
            if (voice != null) voice.Finish();
            if (center != null) center.Dismiss();
            if (breakdown != null) breakdown.Dismiss();
            if (keys != null) keys.Hide();
            foreach (Bar b in bars) b.Close();
            Taskbar.Restore();
            if (glaze != null) glaze.Do("wm-exit");         // Puts every hidden window back first.
            for (int i = 0; i < 20 && Process.GetProcessesByName("glazewm").Length > 0; i++) await Task.Delay(100);
            // Raycast has a keyboard hook too, so a game closes it. Otherwise it stays, ready to open CookOS again.
            foreach (string name in game ? new[] { "glazewm", "Raycast", "Raycast.UIAccess" } : new[] { "glazewm" })
                foreach (Process p in Process.GetProcessesByName(name))
                    try { p.Kill(); } catch (System.ComponentModel.Win32Exception) { } catch (InvalidOperationException) { }
            Shutdown();
        }

        void BuildBars()
        {
            breakdown.Dismiss();
            foreach (Bar b in bars) b.Close();
            bars.Clear();
            foreach (var screen in System.Windows.Forms.Screen.AllScreens)
            {
                var bar = new Bar(screen.Bounds);
                bar.Clicked += delegate(Bar b) { center.Toggle(b, state, voice.Recording); };
                bar.StatClicked += delegate(Bar b, FrameworkElement under, int which) { breakdown.Toggle(under, b.Screen, which); };
                bar.Show();
                bars.Add(bar);
            }
            Render();
        }

        static System.Drawing.Rectangle Here()
        {
            return System.Windows.Forms.Screen.FromPoint(System.Windows.Forms.Cursor.Position).Bounds;
        }

        void On(string name, Dictionary<string, object> data)
        {
            if (closing) return;
            if (name == "application_exiting") { End("GlazeWM closed"); return; }
            if (name == "binding_modes_changed")
                foreach (var mode in Glaze.List(data, "newBindingModes"))
                {
                    string which = (string)mode["name"];
                    if (!which.StartsWith("cook-")) continue;
                    glaze.Do("wm-disable-binding-mode --name " + which);
                    if (which == "cook-keys") keys.Toggle(FocusedScreen());
                    if (which == "cook-voice") voice.Toggle(FocusedScreen());
                    if (which == "cook-next") Next();
                    if (which == "cook-screen") OtherScreen(false);
                    if (which == "cook-send") OtherScreen(true);
                    if (which == "cook-swap") Swap();
                }
            else Refresh();
        }

        System.Drawing.Rectangle FocusedScreen()
        {
            if (state.Screens.Count == 0) return Here();
            return System.Windows.Forms.Screen.FromPoint(state.Screens[state.CurrentScreen]).Bounds;
        }

        /// <summary>Goes to the workspace on the other screen, bringing the focused window if asked.</summary>
        void OtherScreen(bool bring)
        {
            if (state.Screens.Count < 2) return;
            int there = state.On((state.CurrentScreen + 1) % state.Screens.Count);
            if (bring && state.FocusedTile != null) glaze.Do("move --workspace " + there);
            glaze.Do("focus --workspace " + there);
        }

        /// <summary>Trades what the two screens show. Focus stays with your work.</summary>
        void Swap()
        {
            if (state.Screens.Count < 2) return;
            int a = state.CurrentScreen, b = (a + 1) % state.Screens.Count, here = state.Current, there = state.On(b);
            Space other;
            bool full = state.Spaces.TryGetValue(there, out other) && other.Tiles.Count > 0;
            glaze.Do("move-workspace --direction " + Way(a, b));
            if (!full) return;                              // An empty workspace disappears when it is left.
            glaze.Do("focus --workspace " + there);
            glaze.Do("move-workspace --direction " + Way(b, a));
            glaze.Do("focus --workspace " + here);
        }

        string Way(int from, int to)
        {
            int x = state.Screens[to].X - state.Screens[from].X, y = state.Screens[to].Y - state.Screens[from].Y;
            return Math.Abs(x) >= Math.Abs(y) ? (x > 0 ? "right" : "left") : (y > 0 ? "down" : "up");
        }

        void Next()
        {
            Space here;
            if (!state.Spaces.TryGetValue(state.Current, out here)) return;
            List<Tile> tiles = here.Tiles.Where(t => t.State != "minimized").ToList();
            if (tiles.Count < 2) return;
            glaze.Do("focus --container-id " + tiles[(tiles.FindIndex(t => t.Focused) + 1) % tiles.Count].Id);
        }

        async void Refresh()
        {
            int ticket = ++refreshes;
            await Task.Delay(30);                          // One reading for a burst of events.
            if (ticket != refreshes || closing) return;
            var answer = await glaze.Ask("query monitors");
            if (ticket != refreshes || closing || !answer.ContainsKey("data")) return;
            Snapshot next = Snapshot.From(answer);
            foreach (Space s in next.Spaces.Values)
            {
                Tile now = s.Tiles.FirstOrDefault(t => t.Focused);
                Space old;
                s.Last = now != null ? now.Id : state.Spaces.TryGetValue(s.Number, out old) ? old.Last : null;
            }
            state = next;
            Render();
            KeepGrid();
        }

        /// <summary>
        /// Splits the longer side of the focused window, so the third and fourth windows
        /// fall into a 2x2 grid like cook grid makes on the Mac.
        /// </summary>
        async void KeepGrid()
        {
            Tile t = state.FocusedTile;
            if (t == null || t.State != "tiling") return;
            System.Drawing.Rectangle screen = System.Windows.Forms.Screen.FromHandle(t.Handle).WorkingArea;
            string want = t.Rect.Width * screen.Width >= t.Rect.Height * screen.Height ? "horizontal" : "vertical";
            var now = await glaze.Ask("query tiling-direction");
            object is_;
            if (Glaze.Map(now, "data").TryGetValue("tilingDirection", out is_) && (string)is_ != want)
                glaze.Do("set-tiling-direction " + want);
        }

        void Render()
        {
            foreach (Bar b in bars)
            {
                int screen = state.ScreenAt(b.Screen);
                Tile front = state.Front(state.On(screen));
                b.Indicator.Show(state, voice.Recording, screen);
                b.ShowApp(front == null ? "" : Apps.Name(front), screen == state.CurrentScreen);
            }
            if (center != null && center.IsVisible) center.Refresh(state, voice.Recording);
        }

        void Open(string what)
        {
            if (what == "quit") { End("Quit"); return; }
            if (what == "keys") { keys.Toggle(Here()); return; }
            if (what == "tasks")
            {
                try { Process.Start(new ProcessStartInfo("taskmgr.exe") { UseShellExecute = true }); }
                catch (System.ComponentModel.Win32Exception e) { Settings.Log("Task Manager did not open: " + e.Message); }   // Or permission was declined.
                return;
            }
            if (what == "recordings") { Directory.CreateDirectory(Voice.Folder); Process.Start(Voice.Folder); return; }
            Process.Start(new ProcessStartInfo("pwsh.exe", "-NoLogo -NoProfile -File \"" + Path.Combine(root, @"grill\cook.ps1") + "\" open " + what)
                { UseShellExecute = false, CreateNoWindow = true });
        }

        /// <summary>Draws each panel to a PNG with sample windows. Used to check the look.</summary>
        static int Preview(string folder)
        {
            Directory.CreateDirectory(folder);
            var s = new Snapshot { Current = 1, Screens = { new System.Drawing.Point(0, 0), new System.Drawing.Point(1920, 0) } };
            Func<string, double, double, double, double, string, Tile> tile = (p, x, y, w, h, st) =>
                new Tile { Process = p, Title = p, State = st, Rect = new Rect(x, y, w, h), Handle = IntPtr.Zero };
            s.Spaces[1] = new Space { Number = 1, Visible = true, Focused = true, Tiles = { tile("T3 Code (Nightly)", 0, 0, 1, 1, "tiling") } };
            s.Spaces[2] = new Space { Number = 2, Screen = 1, Tiles = { tile("Zen", 0, 0, .66, 1, "tiling"), tile("Explorer", .66, 0, .34, 1, "tiling") } };
            s.Spaces[3] = new Space { Number = 3, Tiles = { tile("Terminal", 0, 0, .5, 1, "tiling"), tile("Zen", .5, 0, .5, .5, "tiling"), tile("Files", .5, .5, .5, .5, "tiling") } };
            s.Spaces[6] = new Space { Number = 6, Screen = 1, Visible = true, Tiles = { tile("Discord", 0, 0, 1, 1, "tiling"), tile("Outlook", 0, 0, 1, 1, "floating") } };
            s.Spaces[8] = new Space { Number = 8, Screen = 1, Tiles = { tile("Spotify", 0, 0, 1, 1, "fullscreen"), tile("Steam", 0, 0, 1, 1, "tiling") } };
            FrameworkElement body;
            for (int i = 0; i < 2; i++)
            {
                var bar = new Bar(new System.Drawing.Rectangle(1920 * i, 0, 1920, 1080));
                bar.Indicator.Show(s, false, i);
                bar.Indicator.BeginAnimation(Indicator.BlockProperty, null);
                bar.Indicator.SetValue(Indicator.BlockProperty, s.On(i) - 1.0);
                bar.ShowApp(Apps.Name(s.Front(s.On(i))), i == 0);
                bar.ShowStats(7, 42, 61, 78);
                body = (FrameworkElement)bar.Content;
                bar.Content = null;
                Save(body, 1920, Path.Combine(folder, i == 0 ? "bar.png" : "bar-right.png"));
            }
            var c = new ControlCenter();
            c.Refresh(s, false);
            body = (FrameworkElement)c.Content; c.Content = null;
            Save(body, 0, Path.Combine(folder, "center.png"));
            Breakdowns(folder);
            var k = new Shortcuts();
            body = k.Draw(); k.Content = null;
            Save(body, 0, Path.Combine(folder, "keys.png"));
            return 0;
        }

        static void Breakdowns(string folder)
        {
            var meter = new Meter { User = 9, Kernel = 4, Busy = 6, TotalRead = 41700000000, TotalWritten = 31000000000,
                                    Cores = Enumerable.Range(0, 16).Select(i => i % 2 == 0 ? 34.0 - i * 2 : 6.0).ToArray() };
            for (int i = 0; i < 400; i++)
            {
                meter.Cpu.Add(14 + 9 * Math.Sin(i / 9.0) + (i % 47 == 0 ? 40 : 0) + i % 5);
                meter.Memory.Add(58 + 4 * Math.Sin(i / 60.0));
                meter.Gpu.Add(i < 300 ? 4 + i % 3 : 92 + i % 7);
                meter.GpuMemory.Add(i < 300 ? 11 : 38);
                meter.Read.Add(i % 31 < 4 ? 9e7 : 1e6);
                meter.Write.Add(i % 23 < 3 ? 5e7 : 3e6);
            }
            meter.Cpu.Add(13);
            Graphics g = meter.Card;
            g.Name = "Sample card"; g.Driver = "600.00"; g.Heat = 57; g.Fan = 83; g.Watts = 126; g.WattLimit = 170; g.Clock = 1.96; g.Total = 12L << 30; g.Used = 9L << 29;
            const long G = 1L << 30;
            var top = new[] { "T3 Code", "Zen", "Spotify", "Discord", "Windows services" }
                .Select((n, i) => new AppUse { Name = n, Cpu = 5.2 / (i + 1), Memory = G * 3 / (i + 2), Read = 4e6 / (i + 1), Write = 9e6 / (i + 1), Gpu = 90 / (i * 6 + 1), GpuMemory = G * 3 / (i + 1) }).ToList();
            var panel = new Breakdown(meter);
            panel.Pretend(new Detail { Processes = 312, Threads = 4812, Clock = 4.66, Total = 16 * G, Used = 10 * G, Apps = 6 * G, Compressed = G, Cached = 4 * G, Free = 2 * G,
                                       Committed = 19 * G, CommitLimit = 24 * G, PageFile = 8 * G, PageFileUsed = G / 4, Rates = true, TopCpu = top, TopMemory = top, TopDisk = top, TopGpu = top, GpuRates = true },
                          new Drive { Model = "Sample SSD", Health = "Good" });
            string[] names = { "cpu.png", "gpu.png", "memory.png", "ssd.png" };
            for (int i = 0; i < names.Length; i++) Save(panel.Build(i), 0, Path.Combine(folder, names[i]));
        }

        static void Save(FrameworkElement e, double width, string path)
        {
            TextOptions.SetTextFormattingMode(e, TextFormattingMode.Ideal);
            if (width > 0) e.Width = width;
            e.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            e.Arrange(new Rect(e.DesiredSize));
            e.UpdateLayout();
            var b = new RenderTargetBitmap((int)(e.ActualWidth * 2), (int)(e.ActualHeight * 2), 192, 192, PixelFormats.Pbgra32);
            b.Render(e);
            var png = new PngBitmapEncoder();
            png.Frames.Add(BitmapFrame.Create(b));
            using (var f = File.Create(path)) png.Save(f);
        }
    }

    /// <summary>Lets the Windows taskbar slide away like the Dock, and puts it back on the way out.</summary>
    static class Taskbar
    {
        static readonly string note = Path.Combine(Settings.Folder, "taskbar.txt");

        public static void Hide()
        {
            var d = new Native.APPBARDATA { cbSize = Marshal.SizeOf(typeof(Native.APPBARDATA)) };
            // Keep the first note if an earlier run could not put it back.
            if (!File.Exists(note)) File.WriteAllText(note, Native.SHAppBarMessage(4, ref d).ToUInt32().ToString());
            Set(1);
        }

        public static void Restore()
        {
            if (!File.Exists(note)) return;
            Set(int.Parse(File.ReadAllText(note)));
            File.Delete(note);
        }

        static void Set(int state)
        {
            var d = new Native.APPBARDATA { cbSize = Marshal.SizeOf(typeof(Native.APPBARDATA)), lParam = new IntPtr(state) };
            Native.SHAppBarMessage(10, ref d);
        }
    }
}
