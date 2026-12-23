using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading;

namespace CookOS
{
    /// <summary>
    /// Notices when a game or its anti-cheat starts, so CookOS can quit.
    /// It compares names in the ordinary process list and never opens, reads or touches a game.
    /// </summary>
    sealed class Games
    {
        // Anti-cheat runs before the game's own window appears. vgk, Vanguard's driver, is always
        // loaded and is not a process, so it does not count as playing.
        static readonly string[] always =
        {
            "vgc", "BEService", "BEService_x64", "EasyAntiCheat", "EasyAntiCheat_EOS", "EasyAntiCheat_Launcher",
            "start_protected_game", "EAAntiCheat.GameService", "EAAntiCheat.GameServiceLauncher", "FACEITService", "faceitclient",
            "VALORANT", "RobloxPlayerBeta", "RobloxPlayerLauncher", "RobloxStudioBeta", "RocketLeague", "FortniteLauncher",
            "FortniteClient-Win64-Shipping_EAC", "League of Legends", "LeagueClient", "Overwatch", "cs2", "cod", "r5apex",
            "Diablo IV", "Wow", "Hearthstone", "destiny2", "Minecraft.Windows", "MinecraftLauncher"
        };

        // Helpers that ship inside game folders but also run for ordinary reasons.
        static readonly Regex ordinary = new Regex(
            "^(java.*|jabswitch|keytool|k(init|list|tab)|orbd|rmi.*|(un)?pack200|policytool|servertool|ssvagent|tnameserv|jp2launcher|jjs|" +
            "dotnet.*|node|python.*|git|cmd|elevate|busybox.*|7z.*|curl|ffmpeg.*|UnityCrashHandler.*|crash.*|.*crash(pad|sender|report).*|" +
            "vc_?redist.*|dxsetup|dotNetFx.*|UE4PrereqSetup.*|unins.*|setup|install(er)?|launcher|cleaner.*|stockfish.*|vconsole2)$",
            RegexOptions.IgnoreCase);

        HashSet<string> names = new HashSet<string>(always, StringComparer.OrdinalIgnoreCase);
        DateTime scanned = DateTime.MinValue;

        /// <summary>The name of a running game, or null.</summary>
        public string Running()
        {
            if (DateTime.UtcNow - scanned > TimeSpan.FromMinutes(5)) Scan();
            string found = null;
            foreach (Process p in Process.GetProcesses())
            {
                if (found == null && (names.Contains(p.ProcessName) ||
                    p.ProcessName.EndsWith("-Win64-Shipping", StringComparison.OrdinalIgnoreCase))) found = p.ProcessName;
                p.Dispose();
            }
            return found;
        }

        public int Known { get { return names.Count; } }

        /// <summary>Reads the program names in every game folder, so new installs are covered too.</summary>
        void Scan()
        {
            var next = new HashSet<string>(always, StringComparer.OrdinalIgnoreCase);
            foreach (string folder in Folders().Distinct(StringComparer.OrdinalIgnoreCase))
                foreach (string exe in Programs(folder, 6))
                {
                    string name = Path.GetFileNameWithoutExtension(exe);
                    if (!ordinary.IsMatch(name)) next.Add(name);
                }
            names = next;
            scanned = DateTime.UtcNow;
        }

        static IEnumerable<string> Folders()
        {
            string x86 = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86);
            string steam = Path.Combine(x86, "Steam");
            yield return Path.Combine(steam, @"steamapps\common");
            string vdf = Path.Combine(steam, @"steamapps\libraryfolders.vdf");
            if (File.Exists(vdf))
                foreach (Match m in Regex.Matches(File.ReadAllText(vdf), "\"path\"\\s+\"(.+?)\""))
                    yield return Path.Combine(m.Groups[1].Value.Replace(@"\\", @"\"), @"steamapps\common");

            string epic = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
                                       @"Epic\EpicGamesLauncher\Data\Manifests");
            if (Directory.Exists(epic))
                foreach (string item in Directory.GetFiles(epic, "*.item"))
                {
                    Match m = Regex.Match(File.ReadAllText(item), "\"InstallLocation\":\\s*\"(.+?)\"");
                    if (m.Success) yield return m.Groups[1].Value.Replace(@"\\", @"\").Replace('/', '\\');
                }
            foreach (DriveInfo drive in DriveInfo.GetDrives().Where(d => d.DriveType == DriveType.Fixed && d.IsReady))
            {
                yield return Path.Combine(drive.Name, "XboxGames");
                yield return Path.Combine(drive.Name, @"Riot Games\VALORANT");
                yield return Path.Combine(drive.Name, @"Riot Games\League of Legends");
            }
            yield return Path.Combine(x86, @"Ubisoft\Ubisoft Game Launcher\games");
        }

        static IEnumerable<string> Programs(string folder, int depth)
        {
            string[] files = new string[0], folders = new string[0];
            try
            {
                if (Directory.Exists(folder))
                {
                    files = Directory.GetFiles(folder, "*.exe");
                    if (depth > 0) folders = Directory.GetDirectories(folder);
                }
            }
            catch (UnauthorizedAccessException) { }
            catch (IOException) { }
            foreach (string f in files) yield return f;
            foreach (string sub in folders)
                if (!Regex.IsMatch(Path.GetFileName(sub), "redist|prereq|jre|java", RegexOptions.IgnoreCase))
                    foreach (string f in Programs(sub, depth - 1)) yield return f;
        }
    }
}
