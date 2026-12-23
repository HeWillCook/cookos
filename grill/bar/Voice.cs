using System;
using System.Collections.Specialized;
using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Threading;

namespace CookOS
{
    /// <summary>Records a voice note to Documents\Voice2File and copies it, ready to paste into T3 Code.</summary>
    sealed class Voice
    {
        public static readonly string Folder = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), "Voice2File");

        const int EscapeKey = 41;
        readonly DispatcherTimer timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(250) };
        readonly TextBlock text = Forge.Text("", 12.5, Forge.Ink, true);
        readonly TextBlock hint = Forge.Text("", 12, Forge.Muted, false);
        readonly System.Windows.Shapes.Ellipse dot = new System.Windows.Shapes.Ellipse
            { Width = 8, Height = 8, Fill = Forge.Scarlet, VerticalAlignment = VerticalAlignment.Center };
        Window pill;
        DateTime began;

        public bool Recording { get; private set; }
        public event Action Changed;

        public Voice() { timer.Tick += delegate { Tick(); }; }

        public void Toggle(System.Drawing.Rectangle screen)
        {
            if (Recording) Finish(); else Start(screen);
        }

        void Start(System.Drawing.Rectangle screen)
        {
            Mci("close cooknote");
            string error = Mci("open new type waveaudio alias cooknote")
                ?? Mci("set cooknote time format ms bitspersample 16 channels 1 samplespersec 16000 bytespersec 32000 alignment 2")
                ?? Mci("record cooknote");
            Pill(screen);
            if (error != null)
            {
                Mci("close cooknote");
                Say("Can't use the microphone", error);
                Settings.Log("Voice: " + error);
                return;
            }
            Recording = true;
            began = DateTime.Now;
            // Esc finishes the note, and only while one is recording.
            Native.RegisterHotKey(new WindowInteropHelper(pill).Handle, EscapeKey, 0x4000, 0x1B);
            timer.Start();
            Tick();
            if (Changed != null) Changed();
        }

        public void Finish()
        {
            if (!Recording) return;
            Recording = false;
            timer.Stop();
            Native.UnregisterHotKey(new WindowInteropHelper(pill).Handle, EscapeKey);
            Directory.CreateDirectory(Folder);
            string file = Path.Combine(Folder, began.ToString("yyyy-MM-dd-HHmmss") + ".wav");
            string error = Mci("stop cooknote") ?? Mci("save cooknote \"" + file + "\"");
            Mci("close cooknote");
            if (error != null || !File.Exists(file)) Say("The note was not saved", error ?? "");
            else
            {
                try
                {
                    if (Settings.Get("voicepath")) Clipboard.SetText(file);
                    else Clipboard.SetFileDropList(new StringCollection { file });
                    Say("Copied", "Ctrl + V to paste");
                }
                catch (System.Runtime.InteropServices.COMException) { Say("Saved, but not copied", Path.GetFileName(file)); }
            }
            if (Changed != null) Changed();
        }

        void Tick()
        {
            TimeSpan t = DateTime.Now - began;
            text.Text = string.Format("{0}:{1:00}", (int)t.TotalMinutes, t.Seconds);
            hint.Text = "Esc to finish and copy";
            dot.Visibility = Visibility.Visible;
        }

        void Say(string title, string detail)
        {
            text.Text = title;
            hint.Text = detail;
            dot.Visibility = Visibility.Collapsed;
            var once = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.2) };
            once.Tick += delegate { once.Stop(); if (!Recording) pill.Hide(); };
            once.Start();
        }

        void Pill(System.Drawing.Rectangle screen)
        {
            if (pill == null)
            {
                pill = new Window { Title = "CookOS Voice", SizeToContent = SizeToContent.Height, Width = 300 };
                Forge.Chromeless(pill, false);
                var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
                row.Children.Add(dot);
                text.Margin = new Thickness(8, 0, 10, 0);
                row.Children.Add(text);
                row.Children.Add(hint);
                Border body = Forge.Button(row, Finish);
                body.Background = Forge.Panel;
                body.BorderBrush = Forge.Line;
                body.BorderThickness = new Thickness(1);
                body.CornerRadius = new CornerRadius(17);
                body.Padding = new Thickness(14, 8, 14, 8);
                body.HorizontalAlignment = HorizontalAlignment.Center;
                pill.Content = body;
                new WindowInteropHelper(pill).EnsureHandle();
                HwndSource.FromHwnd(new WindowInteropHelper(pill).Handle).AddHook(
                    delegate(IntPtr h, int msg, IntPtr w, IntPtr l, ref bool handled)
                    {
                        if (msg == 0x312 && w.ToInt64() == EscapeKey) { handled = true; Finish(); }
                        return IntPtr.Zero;
                    });
            }
            double scale = Bar.Scale;
            pill.Left = (screen.Left + screen.Width / 2.0) / scale - 150;
            pill.Top = screen.Top / scale + Bar.Thick + 10;
            pill.Show();
        }

        static string Mci(string command)
        {
            int code = Native.mciSendString(command, null, 0, IntPtr.Zero);
            if (code == 0) return null;
            var why = new StringBuilder(256);
            Native.mciGetErrorString(code, why, 256);
            return why.ToString();
        }
    }
}
