using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;

namespace CookOS
{
    /// <summary>The shortcut keyboard. The same layers as counter/ShortcutHUD.swift, on a PC keyboard.</summary>
    sealed class Shortcuts : Window
    {
        sealed class Layer
        {
            public string Name, About;
            public string[] Held;
            public Dictionary<string, string[]> Keys = new Dictionary<string, string[]>();
        }

        // Keep these in step with grill/glazewm.yaml, grill/psmux.conf, tmux/ and terminal/nvim.
        static readonly Layer[] layers =
        {
            Make("Caps Lock", "caps", "Works anywhere. Hold Caps Lock, then press a lit key.",
                "1|Dev|Go to workspace 1, Development", "2|Web|Go to workspace 2, Web", "3|Terminal|Go to workspace 3, Terminal",
                "4|Notes|Go to workspace 4, Knowledge", "5|School|Go to workspace 5, School", "6|Comms|Go to workspace 6, Communication",
                "7|Research|Go to workspace 7, Research", "8|Media|Go to workspace 8, Media", "9|Misc|Go to workspace 9, Miscellaneous",
                "space|last workspace|Go back to the previous workspace", "tab|next window|Focus the next window in this workspace",
                "h|left|Focus the window to the left", "j|down|Focus the window below", "k|up|Focus the window above",
                "l|right|Focus the window to the right", "f|expand|Expand this window, or put it back",
                "a|float|Lift this window out of the layout, or put it back", "v|voice|Record a voice note. Tap Escape to finish and copy it",
                "o|screen|Go to the other screen", "s|swap|Swap what the two screens show. You stay with your window",
                "/|this|Open or close this keyboard"),
            Make("Caps Lock + Shift", "caps lshift rshift", "Works anywhere. The same keys as Caps Lock, but they move the window instead.",
                "1|to 1|Move this window to workspace 1, Development", "2|to 2|Move this window to workspace 2, Web",
                "3|to 3|Move this window to workspace 3, Terminal", "4|to 4|Move this window to workspace 4, Knowledge",
                "5|to 5|Move this window to workspace 5, School", "6|to 6|Move this window to workspace 6, Communication",
                "7|to 7|Move this window to workspace 7, Research", "8|to 8|Move this window to workspace 8, Media",
                "9|to 9|Move this window to workspace 9, Miscellaneous", "h|move left|Move this window left",
                "j|move down|Move this window down", "k|move up|Move this window up", "l|move right|Move this window right",
                "o|to screen|Send this window to the other screen and follow it"),
            Make("Alt", "lalt ralt", "For tmux, inside Terminal.",
                "1|win 1|Go to tmux window 1", "2|win 2|Go to tmux window 2", "3|win 3|Go to tmux window 3", "4|win 4|Go to tmux window 4",
                "5|win 5|Go to tmux window 5", "6|win 6|Go to tmux window 6", "7|win 7|Go to tmux window 7", "8|win 8|Go to tmux window 8",
                "9|win 9|Go to tmux window 9", "p|project|Switch to another project", "g|Lazygit|Review this repository in Lazygit",
                "t|new|Open a new tmux window here", "d|split|Split side by side. Add Shift to split top and bottom",
                "f|zoom|Zoom this pane, or put it back", "c|folder|Jump to a folder, at the shell prompt",
                "left|prev|Previous tmux window", "right|next|Next tmux window"),
            Make("Control", "lctrl rctrl", "For panes and the shell, inside Terminal.",
                "h|left|Focus the pane to the left", "j|down|Focus the pane below", "k|up|Focus the pane above",
                "l|right|Focus the pane to the right", "r|history|Search your command history", "t|file|Find a file and insert its path",
                "a|then…|The tmux prefix. Press it, let go, then press one more key"),
            Make("tmux: Control A", "lctrl a", "For tmux. Press Control + A, let go, then press a lit key.",
                "c|new|Open a new tmux window here", "\\|split|Split side by side, using Shift + \\", "-|split|Split top and bottom",
                "z|zoom|Zoom this pane, or put it back", "x|close|Close this pane, after asking", "n|next|Next tmux window",
                "p|prev|Previous tmux window", "w|windows|Pick from every window", "s|sessions|Pick from every session",
                "d|detach|Leave tmux running and step out", "r|reload|Reload the tmux settings", ",|rename|Rename this window",
                "[|copy mode|Scroll and copy. Press V to select and Y to copy"),
            Make("Neovim: Space", "space", "For Neovim, in normal mode. Press Space, let go, then press a lit key.",
                "1|pin 1|Go to pinned file 1", "2|pin 2|Go to pinned file 2", "3|pin 3|Go to pinned file 3", "4|pin 4|Go to pinned file 4",
                "j|tree|Show this file in the file tree", "a|pin|Pin this file", "e|pins|Edit your pinned files",
                "b|break|Add or remove a breakpoint", "s|search…|Then F files, G text, W this word, D problems",
                "g|git…|Then S changed files, P preview a change, D full diff", "c|code…|Then F format, R rename, A fix, B build C#",
                "d|debug…|Then C start, I into, O over, U panels, Q stop")
        };

        static Layer Make(string name, string held, string about, params string[] keys)
        {
            var layer = new Layer { Name = name, Held = held.Split(' '), About = about };
            foreach (string k in keys)
            {
                string[] parts = k.Split('|');
                layer.Keys[parts[0]] = new[] { parts[1], parts[2] };
            }
            return layer;
        }

        // id:width:legend. Every row adds up to 15 units.
        static readonly string[] rows =
        {
            "esc:1.5:esc f1:1:F1 f2:1:F2 f3:1:F3 f4:1:F4 f5:1:F5 f6:1:F6 f7:1:F7 f8:1:F8 f9:1:F9 f10:1:F10 f11:1:F11 f12:1:F12 del:1.5:delete>",
            "`:1:~ 1:1:! 2:1:@ 3:1:# 4:1:$ 5:1:% 6:1:^ 7:1:& 8:1:* 9:1:( 0:1:) -:1:_ =:1:+ back:2:backspace>",
            "tab:1.5:tab q:1 w:1 e:1 r:1 t:1 y:1 u:1 i:1 o:1 p:1 [:1:{ ]:1:} \\:1.5:|",
            "caps:1.75:caps_lock a:1 s:1 d:1 f:1 g:1 h:1 j:1 k:1 l:1 ;:1:: ':1:\" return:2.25:enter>",
            "lshift:2.25:shift z:1 x:1 c:1 v:1 b:1 n:1 m:1 ,:1:< .:1:> /:1:? rshift:2.75:shift>",
            "lctrl:1.25:ctrl win:1.25:win lalt:1.25:alt space:5.25: ralt:1:alt> rctrl:1:ctrl> left:1:← up:1:↑ down:1:↓ right:1:→"
        };

        const double Unit = 58, Gap = 5;
        int layer;
        string pressed, hovered;
        readonly TextBlock about = Forge.Text("", 15, Forge.Steel, false);

        public Shortcuts()
        {
            Title = "CookOS Shortcuts";
            Forge.Chromeless(this, true);
            SizeToContent = SizeToContent.WidthAndHeight;
            WindowStartupLocation = WindowStartupLocation.Manual;
            Deactivated += delegate { Hide(); };
            PreviewKeyDown += Down;
            PreviewKeyUp += delegate { pressed = null; Draw(); };
        }

        public void Toggle(System.Drawing.Rectangle screen)
        {
            if (IsVisible) { Hide(); return; }
            layer = 0;
            pressed = hovered = null;
            Draw();
            var content = (FrameworkElement)Content;
            content.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            double scale = Bar.Scale;
            Left = (screen.Left + screen.Width / 2.0) / scale - content.DesiredSize.Width / 2;
            Top = (screen.Top + screen.Height / 2.0) / scale - content.DesiredSize.Height / 2;
            Show();
            Activate();
        }

        void Down(object sender, KeyEventArgs e)
        {
            Key key = e.Key == Key.System ? e.SystemKey : e.Key;
            e.Handled = true;
            if (key == Key.Escape) { Hide(); return; }
            if (e.IsRepeat) return;
            ModifierKeys mods = Keyboard.Modifiers;
            string id = Id(key);
            if (id == "caps") layer = 0;
            else if (id == "lshift" || id == "rshift") { if (Keyboard.IsKeyDown(Key.F24)) layer = 1; }
            else if (id == "lalt" || id == "ralt") layer = 2;
            else if (id == "lctrl" || id == "rctrl") layer = 3;
            else if (mods == ModifierKeys.Control && id == "a") layer = 4;
            else if (mods == ModifierKeys.None && id == "space") layer = 5;
            pressed = id;
            Draw();
        }

        static string Id(Key key)
        {
            if (key >= Key.A && key <= Key.Z) return key.ToString().ToLowerInvariant();
            if (key >= Key.D0 && key <= Key.D9) return ((int)(key - Key.D0)).ToString();
            switch (key)
            {
                case Key.F24: case Key.CapsLock: return "caps";
                case Key.LeftShift: return "lshift";
                case Key.RightShift: return "rshift";
                case Key.LeftCtrl: return "lctrl";
                case Key.RightCtrl: return "rctrl";
                case Key.LeftAlt: return "lalt";
                case Key.RightAlt: return "ralt";
                case Key.Space: return "space";
                case Key.Tab: return "tab";
                case Key.Left: return "left";
                case Key.Right: return "right";
                case Key.Up: return "up";
                case Key.Down: return "down";
                case Key.OemQuestion: return "/";
                case Key.OemComma: return ",";
                case Key.OemMinus: return "-";
                case Key.OemPipe: return "\\";
                case Key.OemOpenBrackets: return "[";
                default: return key.ToString();
            }
        }

        public FrameworkElement Draw()
        {
            var stack = new StackPanel();
            var tabs = new DockPanel { LastChildFill = false };
            for (int i = 0; i < layers.Length; i++)
            {
                int n = i;
                Border tab = Forge.Button(Forge.Text(layers[i].Name, 12.5, i == layer ? Forge.Ink : Forge.Muted, i == layer),
                                          delegate { layer = n; Draw(); });
                tab.Padding = new Thickness(11, 6, 11, 6);
                tab.CornerRadius = new CornerRadius(7);
                if (i == layer) tab.Background = Forge.Raised;
                tab.Margin = new Thickness(0, 0, 4, 0);
                tabs.Children.Add(tab);
            }
            Border close = Forge.Button(Forge.Text("Close", 12, Forge.Muted, false), Hide);
            close.Padding = new Thickness(8, 6, 0, 6);
            DockPanel.SetDock(close, Dock.Right);
            tabs.Children.Add(close);
            stack.Children.Add(tabs);

            if (about.Parent != null) ((Panel)about.Parent).Children.Remove(about);
            about.Margin = new Thickness(0, 14, 0, 14);
            stack.Children.Add(about);
            Explain();

            var board = new StackPanel { Margin = new Thickness(12, 12, 12 - Gap, 12 - Gap) };
            foreach (string row in rows)
            {
                var line = new StackPanel { Orientation = Orientation.Horizontal };
                foreach (string key in row.Split(' ')) line.Children.Add(Cap(key));
                board.Children.Add(line);
            }
            stack.Children.Add(new Border { Child = board, CornerRadius = new CornerRadius(13), Background = Forge.Hex("#20242B") });
            stack.Children.Add(Footer());
            var panel = new Border
            {
                Child = stack, Padding = new Thickness(22), CornerRadius = new CornerRadius(18), Background = Forge.Panel,
                BorderBrush = Forge.Line, BorderThickness = new Thickness(1)
            };
            Content = panel;
            return panel;
        }

        void Explain()
        {
            string key = pressed ?? hovered;
            string[] use;
            bool found = key != null && layers[layer].Keys.TryGetValue(key, out use);
            use = found ? layers[layer].Keys[key] : null;
            about.Text = found ? use[1] : layers[layer].About;
            about.Foreground = found ? Forge.Ink : Forge.Steel;
            about.FontWeight = found ? FontWeights.SemiBold : FontWeights.Normal;
        }

        UIElement Cap(string spec)
        {
            // The key itself can be a colon, so read the id and width from the left.
            int a = spec.IndexOf(':', 1);
            string id = spec.Substring(0, a);
            string[] rest = spec.Substring(a + 1).Split(new[] { ':' }, 2);
            double width = double.Parse(rest[0], System.Globalization.CultureInfo.InvariantCulture) * Unit - Gap;
            string legend = rest.Length > 1 ? rest[1].Replace('_', ' ') : "";
            bool word = legend.TrimEnd('>').Length > 1 && !legend.StartsWith("F1") || legend == "F1";
            bool function = id.Length > 1 && id[0] == 'f';

            string[] use;
            Layer now = layers[layer];
            bool lit = now.Keys.TryGetValue(id, out use), held = now.Held.Contains(id);
            Brush ink = held ? Forge.Bg : lit ? Forge.White : Forge.Hex("#6B7686");

            var face = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            var side = HorizontalAlignment.Center;
            if (word && !function)
            {
                bool right = legend.EndsWith(">");
                side = right ? HorizontalAlignment.Right : HorizontalAlignment.Left;
                face.VerticalAlignment = VerticalAlignment.Bottom;
                face.Margin = new Thickness(5, 0, 5, 5);
                face.Children.Add(Line(legend.TrimEnd('>'), 11, ink, lit || held, side));
            }
            else if (function || "←↑↓→".Contains(legend) && legend != "")
                face.Children.Add(Line(legend, function ? 10 : 14, ink, lit, side));
            else if (id != "space")
            {
                if (legend != "" && !lit) face.Children.Add(Line(legend, 11, ink, false, side));
                face.Children.Add(Line(id.ToUpperInvariant(), legend != "" && !lit ? 13 : 16, ink, lit || held, side));
            }
            if (lit) face.Children.Add(Line(use[0], 10.5, held ? Forge.Bg : Forge.Hex("#C8DCFF"), false, side));

            var cap = new Border
            {
                Width = width, Height = Unit - Gap, Margin = new Thickness(0, 0, Gap, Gap), CornerRadius = new CornerRadius(7), Child = face,
                Background = held ? Forge.Scarlet : lit ? Forge.Hex("#26354F") : Forge.Hex("#0C0E11"),
                BorderThickness = new Thickness(1.5), BorderBrush = pressed == id ? Forge.Steel : Brushes.Transparent
            };
            cap.MouseEnter += delegate { hovered = id; if (lit) cap.BorderBrush = Forge.Steel; Explain(); };
            cap.MouseLeave += delegate { if (hovered == id) hovered = null; cap.BorderBrush = Brushes.Transparent; Explain(); };
            return cap;
        }

        static TextBlock Line(string text, double size, Brush brush, bool bold, HorizontalAlignment side)
        {
            TextBlock t = Forge.Text(text, size, brush, bold);
            t.HorizontalAlignment = side;
            return t;
        }

        static UIElement Footer()
        {
            string[] typed = { "z name", "jump to a folder", "zi", "pick a folder", "y", "browse files", "cook", "every CookOS command", "cook status", "check this PC" };
            var t = Forge.Text("", 12, Forge.Muted, false);
            t.Margin = new Thickness(0, 16, 0, 0);
            t.Inlines.Add(new Run("In the shell, type"));
            for (int i = 0; i < typed.Length; i += 2)
            {
                t.Inlines.Add(new Run("     " + typed[i]) { FontFamily = Forge.Mono, Foreground = Forge.Ink });
                t.Inlines.Add(new Run("  " + typed[i + 1]));
            }
            return t;
        }
    }
}
