using System;
using System.Collections.Generic;
using System.Linq;
using System.Net.WebSockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;

namespace CookOS
{
    using Json = Dictionary<string, object>;

    /// <summary>One window, placed inside its workspace from 0 to 1.</summary>
    sealed class Tile
    {
        public string Id, Process, Title, State;
        public IntPtr Handle;
        public Rect Rect;
        public bool Focused;
    }

    sealed class Space
    {
        public int Number;
        public int Screen;                     // Counted from the left, starting at 0.
        public bool Visible, Focused;
        public string Last;                    // The window focused here most recently.
        public List<Tile> Tiles = new List<Tile>();
    }

    /// <summary>What GlazeWM reports: which workspaces exist and what is in them.</summary>
    sealed class Snapshot
    {
        public Dictionary<int, Space> Spaces = new Dictionary<int, Space>();
        public int Current = 1;
        public List<System.Drawing.Point> Screens = new List<System.Drawing.Point>();   // Top left corners.

        /// <summary>The workspace showing on a screen.</summary>
        public int On(int screen)
        {
            Space s = Spaces.Values.FirstOrDefault(x => x.Visible && x.Screen == screen);
            return s == null ? Current : s.Number;
        }

        public int ScreenAt(System.Drawing.Rectangle bounds) { return Math.Max(0, Screens.IndexOf(bounds.Location)); }

        public int CurrentScreen { get { Space s; return Spaces.TryGetValue(Current, out s) ? s.Screen : 0; } }

        /// <summary>The window in front on a workspace, even while you work on the other screen.</summary>
        public Tile Front(int number)
        {
            Space s;
            if (!Spaces.TryGetValue(number, out s)) return null;
            return s.Tiles.FirstOrDefault(t => t.Focused) ?? s.Tiles.FirstOrDefault(t => t.Id == s.Last) ?? s.Tiles.FirstOrDefault(t => t.State != "minimized");
        }

        public Tile FocusedTile
        {
            get { return Spaces.Values.Where(s => s.Focused).SelectMany(s => s.Tiles).FirstOrDefault(t => t.Focused); }
        }

        public static Snapshot From(Json response)
        {
            var next = new Snapshot();
            List<Json> monitors = Glaze.List(Glaze.Map(response, "data"), "monitors").OrderBy(m => Convert.ToInt32(m["x"])).ToList();
            foreach (Json monitor in monitors)
            {
                next.Screens.Add(new System.Drawing.Point(Convert.ToInt32(monitor["x"]), Convert.ToInt32(monitor["y"])));
                foreach (Json w in Glaze.List(monitor, "children"))
                {
                    int n;
                    if (!int.TryParse(Convert.ToString(w["name"]), out n) || n < 1 || n > 9) continue;
                    var space = new Space { Number = n, Screen = next.Screens.Count - 1, Visible = (bool)w["isDisplayed"], Focused = (bool)w["hasFocus"] };
                    if (space.Focused) next.Current = n;
                    Collect(w, w, space.Tiles);
                    next.Spaces[n] = space;
                }
            }
            return next;
        }

        static void Collect(Json node, Json space, List<Tile> into)
        {
            foreach (Json child in Glaze.List(node, "children"))
            {
                if ((string)child["type"] != "window") { Collect(child, space, into); continue; }
                double w = Math.Max(1, Num(space, "width")), h = Math.Max(1, Num(space, "height"));
                into.Add(new Tile
                {
                    Id = (string)child["id"],
                    Process = Convert.ToString(child["processName"]),
                    Title = Convert.ToString(child["title"]),
                    State = Convert.ToString(Glaze.Map(child, "state")["type"]),
                    Handle = new IntPtr(Convert.ToInt64(child["handle"])),
                    Focused = (bool)child["hasFocus"],
                    Rect = new Rect((Num(child, "x") - Num(space, "x")) / w, (Num(child, "y") - Num(space, "y")) / h,
                                    Num(child, "width") / w, Num(child, "height") / h)
                });
            }
        }

        static double Num(Json j, string key) { return Convert.ToDouble(j[key]); }
    }

    /// <summary>Talks to GlazeWM over its local socket.</summary>
    sealed class Glaze
    {
        readonly ClientWebSocket socket = new ClientWebSocket();
        readonly SemaphoreSlim sending = new SemaphoreSlim(1);
        readonly Dictionary<string, Queue<TaskCompletionSource<Json>>> waiting = new Dictionary<string, Queue<TaskCompletionSource<Json>>>();
        readonly JavaScriptSerializer json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };

        public event Action<string, Json> Event;
        public event Action Closed;

        public static Json Map(Json j, string key) { return j != null && j.ContainsKey(key) ? j[key] as Json ?? new Json() : new Json(); }
        public static IEnumerable<Json> List(Json j, string key)
        {
            object v;
            var list = j != null && j.TryGetValue(key, out v) ? v as System.Collections.IEnumerable : null;
            return list == null ? Enumerable.Empty<Json>() : list.OfType<Json>().ToList();
        }

        public async Task<bool> Connect()
        {
            try
            {
                await socket.ConnectAsync(new Uri("ws://127.0.0.1:6123"), CancellationToken.None);
            }
            catch (WebSocketException) { return false; }
            Receive();
            await Ask("sub --events all");
            return true;
        }

        public async Task<Json> Ask(string message)
        {
            var done = new TaskCompletionSource<Json>();
            lock (waiting)
            {
                if (!waiting.ContainsKey(message)) waiting[message] = new Queue<TaskCompletionSource<Json>>();
                waiting[message].Enqueue(done);
            }
            await sending.WaitAsync();
            try
            {
                await socket.SendAsync(new ArraySegment<byte>(Encoding.UTF8.GetBytes(message)),
                    WebSocketMessageType.Text, true, CancellationToken.None);
            }
            catch (Exception) { done.TrySetResult(new Json()); }
            finally { sending.Release(); }
            return await done.Task;
        }

        public async void Do(string command)
        {
            Json answer = await Ask("command " + command);
            if (answer.ContainsKey("success") && !(bool)answer["success"])
                Settings.Log("GlazeWM refused \"" + command + "\": " + answer["error"]);
        }

        async void Receive()
        {
            var buffer = new byte[64 * 1024];
            var text = new List<byte>();
            try
            {
                while (socket.State == WebSocketState.Open)
                {
                    WebSocketReceiveResult part = await socket.ReceiveAsync(new ArraySegment<byte>(buffer), CancellationToken.None);
                    if (part.MessageType == WebSocketMessageType.Close) break;
                    text.AddRange(buffer.Take(part.Count));
                    if (!part.EndOfMessage) continue;
                    string whole = Encoding.UTF8.GetString(text.ToArray());
                    text.Clear();
                    Handle(json.Deserialize<Json>(whole));
                }
            }
            catch (WebSocketException) { }
            catch (System.IO.IOException) { }
            lock (waiting)
                foreach (var queue in waiting.Values)
                    while (queue.Count > 0) queue.Dequeue().TrySetResult(new Json());
            if (Closed != null) Closed();
        }

        void Handle(Json message)
        {
            if ((string)message["messageType"] == "client_response")
            {
                TaskCompletionSource<Json> done = null;
                string key = (string)message["clientMessage"];
                lock (waiting)
                    if (waiting.ContainsKey(key) && waiting[key].Count > 0) done = waiting[key].Dequeue();
                if (done != null) done.TrySetResult(message);
                return;
            }
            Json data = Map(message, "data");
            if (data.ContainsKey("eventType") && Event != null) Event((string)data["eventType"], data);
        }
    }
}
