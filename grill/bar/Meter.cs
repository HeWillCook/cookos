using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Media;

namespace CookOS
{
    /// <summary>What one app is using. Several processes with the same program count as one.</summary>
    sealed class AppUse
    {
        public string Name;
        public ImageSource Icon;
        public double Cpu, Read, Write;                // Percent of the whole PC, then bytes a second. Windows counts cached files too.
        public long Memory;
        public double Gpu;                             // Percent of the busiest part of the card this app uses.
        public long GpuMemory;
    }

    /// <summary>The slower readings, taken only while a breakdown is open.</summary>
    sealed class Detail
    {
        public int Processes, Threads;
        public double Clock;                           // GHz
        public long Total, Used, Apps, Compressed, Cached, Free, Committed, CommitLimit, PageFile, PageFileUsed;
        public bool Rates;                             // Per-app speeds need two readings.
        public bool GpuRates;
        public List<AppUse> TopCpu, TopMemory, TopDisk, TopGpu;
        /// <summary>Windows, its drivers and cache, and memory that apps share.</summary>
        public long System { get { return Math.Max(0, Used - Apps - Compressed); } }
    }

    /// <summary>The drive Windows runs from.</summary>
    sealed class Drive
    {
        public string Model = "", Health = "Unknown";
    }

    /// <summary>
    /// Reads the PC the way Task Manager does, from counters Windows already keeps.
    /// It needs no driver or admin rights, and never opens another process, so games and anti-cheat are left alone.
    /// </summary>
    sealed class Meter
    {
        public const int Keep = 900;                   // Fifteen minutes, one reading a second.

        public readonly List<double> Cpu = new List<double>(), Memory = new List<double>(),
                                     Read = new List<double>(), Write = new List<double>(),
                                     Gpu = new List<double>(), GpuMemory = new List<double>();
        public readonly Graphics Card = new Graphics();
        public double User, Kernel, Busy;              // Percent
        public double[] Cores = new double[0];
        public long TotalRead, TotalWritten;
        public bool HasCard;

        long[] lastCores;
        long lastRead, lastWritten, lastIdle, lastQuery;
        readonly IntPtr disk = CreateFile(@"\\.\C:", 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);   // No access asked for, so no admin.

        public Meter() { ReadCores(); ReadDisk(); }

        /// <summary>One reading a second. Cheap enough to run all the time, so the charts are never empty.</summary>
        public void Tick()
        {
            ReadCores();
            ReadDisk();
            Add(Memory, Machine.Memory());
            if (Card.Read()) { Add(Gpu, Card.Load); Add(GpuMemory, 100.0 * Card.Used / Card.Total); HasCard = true; }
            else HasCard = false;
        }

        /// <summary>Average of the last few seconds, or null before there are that many.</summary>
        public static double? Average(List<double> of, int seconds)
        {
            if (of.Count < seconds) return null;
            return of.Skip(of.Count - seconds).Average();
        }

        static void Add(List<double> to, double value)
        {
            to.Add(value);
            if (to.Count > Keep) to.RemoveAt(0);
        }

        void ReadCores()
        {
            const int Each = 48;                       // idle, kernel (idle included), user, then two we do not use
            int count = Environment.ProcessorCount, need;
            IntPtr b = Marshal.AllocHGlobal(Each * count);
            try
            {
                if (NtQuerySystemInformation(8, b, Each * count, out need) != 0) return;
                var now = new long[count * 3];
                for (int i = 0; i < count; i++) Marshal.Copy(new IntPtr(b.ToInt64() + i * Each), now, i * 3, 3);
                if (lastCores != null)
                {
                    var cores = new double[count];
                    double idle = 0, kernel = 0, user = 0;
                    for (int i = 0; i < count; i++)
                    {
                        double di = now[i * 3] - lastCores[i * 3], dk = now[i * 3 + 1] - lastCores[i * 3 + 1], du = now[i * 3 + 2] - lastCores[i * 3 + 2];
                        cores[i] = dk + du <= 0 ? 0 : Math.Max(0, 100 * (dk + du - di) / (dk + du));
                        idle += di; kernel += dk; user += du;
                    }
                    double all = kernel + user;
                    if (all <= 0) return;
                    Cores = cores;
                    User = 100 * user / all;
                    Kernel = Math.Max(0, 100 * (kernel - idle) / all);
                    Add(Cpu, User + Kernel);
                }
                lastCores = now;
            }
            finally { Marshal.FreeHGlobal(b); }
        }

        void ReadDisk()
        {
            var o = new byte[88];
            int size;
            if (!DeviceIoControl(disk, 0x70020, null, 0, o, o.Length, out size, IntPtr.Zero)) return;
            long read = BitConverter.ToInt64(o, 0), written = BitConverter.ToInt64(o, 8),
                 idle = BitConverter.ToInt64(o, 32), query = BitConverter.ToInt64(o, 56);
            double time = query - lastQuery;           // 100 ns steps
            if (lastQuery > 0 && time > 0)
            {
                Add(Read, Math.Max(0, (read - lastRead) * 1e7 / time));
                Add(Write, Math.Max(0, (written - lastWritten) * 1e7 / time));
                Busy = Math.Max(0, Math.Min(100, 100 * (1 - (idle - lastIdle) / time)));
            }
            TotalRead = lastRead = read; TotalWritten = lastWritten = written; lastIdle = idle; lastQuery = query;
        }

        // Everything below runs on a worker thread, one reading at a time.

        sealed class Past { public long Cpu, Read, Write; }

        Dictionary<string, Past> before;
        readonly Stopwatch since = new Stopwatch();
        IntPtr query, speed, unused, paging;
        double baseClock;

        /// <summary>Asks about the graphics card only when its panel is open, because that part is slower.</summary>
        public Detail Look(bool card)
        {
            var d = new Detail();
            var m = Machine.Status();
            d.Total = (long)m.ullTotalPhys;
            d.Used = d.Total - (long)m.ullAvailPhys;
            d.CommitLimit = (long)m.ullTotalPageFile;
            d.Committed = d.CommitLimit - (long)m.ullAvailPageFile;
            d.PageFile = Math.Max(0, d.CommitLimit - d.Total);
            ReadCounters(d, (long)m.ullAvailPhys);
            if (card) Card.ReadMore();
            ReadProcesses(d, card);
            return d;
        }

        void ReadCounters(Detail d, long available)
        {
            if (query == IntPtr.Zero)
            {
                object mhz = Microsoft.Win32.Registry.GetValue(@"HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0", "~MHz", 0);
                baseClock = Convert.ToDouble(mhz) / 1000;
                PdhOpenQuery(null, IntPtr.Zero, out query);
                PdhAddEnglishCounter(query, @"\Processor Information(_Total)\% Processor Performance", IntPtr.Zero, out speed);
                PdhAddEnglishCounter(query, @"\Memory\Free & Zero Page List Bytes", IntPtr.Zero, out unused);
                PdhAddEnglishCounter(query, @"\Paging File(_Total)\% Usage", IntPtr.Zero, out paging);
            }
            PdhCollectQueryData(query);
            d.Clock = baseClock * Counter(speed) / 100;
            d.Free = Math.Min(available, (long)Counter(unused));
            d.Cached = available - d.Free;
            d.PageFileUsed = (long)(d.PageFile * Counter(paging) / 100);
        }

        static double Counter(IntPtr counter)
        {
            PDHVALUE v;
            return PdhGetFormattedCounterValue(counter, 0x8200, IntPtr.Zero, out v) == 0 ? v.Value : 0;
        }

        /// <summary>One call lists every process with its totals. No process is opened.</summary>
        void ReadProcesses(Detail d, bool card)
        {
            int size = 1 << 20, need;
            IntPtr b = Marshal.AllocHGlobal(size);
            try
            {
                int answer;
                while ((answer = NtQuerySystemInformation(5, b, size, out need)) == unchecked((int)0xC0000004))
                {
                    Marshal.FreeHGlobal(b);
                    b = IntPtr.Zero;
                    size = need + (1 << 17);
                    b = Marshal.AllocHGlobal(size);
                }
                if (answer != 0) { d.TopCpu = d.TopMemory = d.TopDisk = d.TopGpu = new List<AppUse>(); return; }

                double seconds = since.Elapsed.TotalSeconds;
                Dictionary<string, Past> old = before != null && seconds < 5 ? before : null;     // Not since the last time it was open.
                since.Restart();
                before = new Dictionary<string, Past>();
                d.Rates = old != null && seconds > 0;
                var apps = new Dictionary<string, AppUse>(StringComparer.OrdinalIgnoreCase);
                var ids = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
                var owners = new Dictionary<int, AppUse>();

                for (IntPtr p = b; ; p = new IntPtr(p.ToInt64() + Marshal.ReadInt32(p)))
                {
                    int pid = (int)Marshal.ReadInt64(p, 80);
                    if (pid != 0)                      // 0 is idle time.
                    {
                        d.Processes++;
                        d.Threads += Marshal.ReadInt32(p, 4);
                        IntPtr text = Marshal.ReadIntPtr(p, 64);
                        string file = text == IntPtr.Zero ? "System" : Marshal.PtrToStringUni(text, (ushort)Marshal.ReadInt16(p, 56) / 2);
                        long memory = Marshal.ReadInt64(p, 8);
                        if (file == "Memory Compression") d.Compressed = Marshal.ReadInt64(p, 144);
                        else
                        {
                            var now = new Past { Cpu = Marshal.ReadInt64(p, 40) + Marshal.ReadInt64(p, 48), Read = Marshal.ReadInt64(p, 232), Write = Marshal.ReadInt64(p, 240) };
                            string key = pid + "/" + Marshal.ReadInt64(p, 32);        // Windows reuses process numbers.
                            before[key] = now;
                            AppUse a;
                            if (!apps.TryGetValue(file, out a)) { apps[file] = a = new AppUse { Name = file }; ids[file] = pid; }
                            owners[pid] = a;
                            a.Memory += memory;
                            d.Apps += memory;
                            Past then;
                            if (d.Rates && old.TryGetValue(key, out then))
                            {
                                a.Cpu += 100 * (now.Cpu - then.Cpu) / (seconds * 1e7 * Environment.ProcessorCount);
                                a.Read += (now.Read - then.Read) / seconds;
                                a.Write += (now.Write - then.Write) / seconds;
                            }
                        }
                    }
                    if (Marshal.ReadInt32(p) == 0) break;
                }
                d.Apps = Math.Min(d.Apps, d.Used - d.Compressed);

                d.TopCpu = apps.Values.Where(a => a.Cpu >= 0.05).OrderByDescending(a => a.Cpu).Take(5).ToList();
                d.TopMemory = apps.Values.OrderByDescending(a => a.Memory).Take(5).ToList();
                d.TopDisk = apps.Values.Where(a => a.Read + a.Write >= 1000).OrderByDescending(a => a.Read + a.Write).Take(5).ToList();
                d.TopGpu = new List<AppUse>();
                if (card)
                {
                    d.GpuRates = ReadCard(owners);
                    d.TopGpu = apps.Values.Where(a => a.Gpu >= 0.05 || a.GpuMemory > 0).OrderByDescending(a => Math.Round(a.Gpu)).ThenByDescending(a => a.GpuMemory).Take(5).ToList();
                }
                foreach (AppUse a in d.TopCpu.Concat(d.TopMemory).Concat(d.TopDisk).Concat(d.TopGpu).Distinct().ToList())
                {
                    string file = a.Name;
                    Programs.Describe(file, ids[file], a);
                }
            }
            finally { Marshal.FreeHGlobal(b); }
        }

        IntPtr cardQuery, cardLoad, cardMemory;
        readonly Stopwatch cardSince = new Stopwatch();

        /// <summary>
        /// Splits the card between apps. Windows counts each engine of the card apart, such as 3D, copy and video,
        /// so an app's load is its busiest engine, like in Task Manager. False until there are two readings.
        /// </summary>
        bool ReadCard(Dictionary<int, AppUse> owners)
        {
            if (cardQuery == IntPtr.Zero)
            {
                PdhOpenQuery(null, IntPtr.Zero, out cardQuery);
                PdhAddEnglishCounter(cardQuery, @"\GPU Engine(*)\Utilization Percentage", IntPtr.Zero, out cardLoad);
                PdhAddEnglishCounter(cardQuery, @"\GPU Process Memory(*)\Dedicated Usage", IntPtr.Zero, out cardMemory);
            }
            bool fresh = cardSince.IsRunning && cardSince.Elapsed.TotalSeconds < 5;
            cardSince.Restart();
            PdhCollectQueryData(cardQuery);
            var engines = new Dictionary<AppUse, Dictionary<string, double>>();
            foreach (var c in Counters(cardLoad))
            {
                AppUse a = Owner(c.Key, owners);
                if (a == null || c.Value <= 0) continue;
                Dictionary<string, double> mine;
                if (!engines.TryGetValue(a, out mine)) engines[a] = mine = new Dictionary<string, double>();
                string engine = c.Key.Substring(c.Key.IndexOf("_luid_", StringComparison.Ordinal) + 1);
                double sum;
                mine.TryGetValue(engine, out sum);
                mine[engine] = sum + c.Value;
            }
            if (fresh) foreach (var e in engines) e.Key.Gpu = Math.Min(100, e.Value.Values.Max());
            foreach (var c in Counters(cardMemory))
            {
                AppUse a = Owner(c.Key, owners);
                if (a != null) a.GpuMemory += (long)c.Value;
            }
            return fresh;
        }

        /// <summary>Counter names start like pid_5468_luid_0x00000000_0x0000E6CE.</summary>
        static AppUse Owner(string counter, Dictionary<int, AppUse> owners)
        {
            string[] parts = counter.Split('_');
            int pid;
            AppUse a;
            return parts.Length > 2 && int.TryParse(parts[1], out pid) && owners.TryGetValue(pid, out a) ? a : null;
        }

        static List<KeyValuePair<string, double>> Counters(IntPtr counter)
        {
            const int Each = 24;                       // Name, status, value
            var all = new List<KeyValuePair<string, double>>();
            uint size = 0, count;
            if (PdhGetFormattedCounterArray(counter, 0x8200, ref size, out count, IntPtr.Zero) != 0x800007D2) return all;   // Says how much room it needs.
            IntPtr b = Marshal.AllocHGlobal((int)size);
            try
            {
                if (PdhGetFormattedCounterArray(counter, 0x8200, ref size, out count, b) != 0) return all;
                for (int i = 0; i < count; i++)
                {
                    var p = new IntPtr(b.ToInt64() + i * Each);
                    if (Marshal.ReadInt32(p, 8) <= 1)  // 0 and 1 are good readings.
                        all.Add(new KeyValuePair<string, double>(Marshal.PtrToStringUni(Marshal.ReadIntPtr(p)), BitConverter.Int64BitsToDouble(Marshal.ReadInt64(p, 16))));
                }
                return all;
            }
            finally { Marshal.FreeHGlobal(b); }
        }

        /// <summary>The model name, and what Windows says about its health.</summary>
        public Drive LookAtDrive()
        {
            var d = new Drive();
            var ask = new byte[12];                    // All zero asks for the ordinary description.
            var o = new byte[1024];
            int size;
            if (DeviceIoControl(disk, 0x2D1400, ask, ask.Length, o, o.Length, out size, IntPtr.Zero))
            {
                int at = BitConverter.ToInt32(o, 16);
                if (at > 0 && at < size) d.Model = Regex.Replace(Encoding.ASCII.GetString(o, at, size - at).Split('\0')[0].Trim(), @"\s+", " ");
            }
            o = new byte[12];
            if (!DeviceIoControl(disk, 0x2D1080, null, 0, o, o.Length, out size, IntPtr.Zero)) return d;
            int number = BitConverter.ToInt32(o, 4);
            try
            {
                using (var search = new System.Management.ManagementObjectSearcher(@"root\Microsoft\Windows\Storage",
                    "SELECT HealthStatus FROM MSFT_PhysicalDisk WHERE DeviceId='" + number + "'"))
                    foreach (var found in search.Get())
                    {
                        int health = Convert.ToInt32(found["HealthStatus"]);       // 5 is unknown.
                        if (health <= 2) d.Health = new[] { "Good", "Warning", "Failing" }[health];
                    }
            }
            catch (System.Management.ManagementException) { }
            catch (COMException) { }
            return d;
        }

        public static string Processor()
        {
            string name = Convert.ToString(Microsoft.Win32.Registry.GetValue(
                @"HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0", "ProcessorNameString", ""));
            name = Regex.Replace(name, @"\((R|TM)\)|\bCPU\b|@.*$|^\d+th Gen", "");
            return Regex.Replace(name, @"\s+", " ").Trim();
        }

        [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int what, IntPtr into, int size, out int need);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr CreateFile(string name, uint access, uint share, IntPtr security, uint how, uint flags, IntPtr template);
        [DllImport("kernel32.dll")]
        static extern bool DeviceIoControl(IntPtr h, uint code, byte[] ask, int askSize, byte[] answer, int answerSize, out int size, IntPtr overlapped);
        [StructLayout(LayoutKind.Explicit, Size = 16)]
        struct PDHVALUE { [FieldOffset(0)] public uint Status; [FieldOffset(8)] public double Value; }
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhOpenQuery(string source, IntPtr user, out IntPtr query);
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhAddEnglishCounter(IntPtr query, string path, IntPtr user, out IntPtr counter);
        [DllImport("pdh.dll")] static extern uint PdhCollectQueryData(IntPtr query);
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)]
        static extern uint PdhGetFormattedCounterArray(IntPtr counter, uint format, ref uint size, out uint count, IntPtr into);
        [DllImport("pdh.dll")] static extern uint PdhGetFormattedCounterValue(IntPtr counter, uint format, IntPtr type, out PDHVALUE value);
    }

    /// <summary>Friendly names and icons for running programs, found from their number without opening them.</summary>
    static class Programs
    {
        static readonly Dictionary<string, AppUse> known = new Dictionary<string, AppUse>(StringComparer.OrdinalIgnoreCase);
        static Dictionary<string, string> drives;

        public static void Describe(string file, int pid, AppUse a)
        {
            AppUse k;
            if (!known.TryGetValue(file, out k)) known[file] = k = Find(file, pid);
            a.Name = k.Name;
            a.Icon = k.Icon;
        }

        static AppUse Find(string file, int pid)
        {
            var a = new AppUse { Name = Regex.Replace(file, @"\.exe$", "", RegexOptions.IgnoreCase) };
            if (a.Name.Equals("svchost", StringComparison.OrdinalIgnoreCase)) { a.Name = "Windows services"; return a; }
            if (a.Name.Equals("MsMpEng", StringComparison.OrdinalIgnoreCase)) a.Name = "Microsoft Defender";    // Its file is protected.
            string path = PathOf(pid);
            if (path == null) return a;
            try
            {
                string told = FileVersionInfo.GetVersionInfo(path).FileDescription;
                if (!string.IsNullOrWhiteSpace(told) && told.Length < 40) a.Name = Regex.Replace(told.Trim(), @"\s*\(.*\)$", "");
            }
            catch (IOException) { }
            a.Icon = Apps.FromFile(path);
            return a;
        }

        static string PathOf(int pid)
        {
            const int Room = 1024;
            IntPtr text = Marshal.AllocHGlobal(Room), ask = Marshal.AllocHGlobal(24);
            try
            {
                Marshal.WriteInt64(ask, 0, pid);
                Marshal.WriteInt64(ask, 8, (long)Room << 16);          // Length 0, room for 1024 bytes.
                Marshal.WriteIntPtr(ask, 16, text);
                int need;
                if (NtQuerySystemInformation(88, ask, 24, out need) != 0) return null;
                string path = Marshal.PtrToStringUni(text, (ushort)Marshal.ReadInt16(ask, 8) / 2);
                foreach (var d in Drives())
                    if (path.StartsWith(d.Key + "\\", StringComparison.OrdinalIgnoreCase)) return d.Value + path.Substring(d.Key.Length);
                return null;
            }
            finally { Marshal.FreeHGlobal(text); Marshal.FreeHGlobal(ask); }
        }

        /// <summary>Windows answers with names like \Device\HarddiskVolume3 instead of C:.</summary>
        static Dictionary<string, string> Drives()
        {
            if (drives != null) return drives;
            drives = new Dictionary<string, string>();
            foreach (string letter in Environment.GetLogicalDrives())
            {
                var target = new StringBuilder(512);
                if (QueryDosDevice(letter.TrimEnd('\\'), target, target.Capacity) > 0) drives[target.ToString()] = letter.TrimEnd('\\');
            }
            return drives;
        }

        [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int what, IntPtr into, int size, out int need);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern uint QueryDosDevice(string name, StringBuilder target, int size);
    }
}
