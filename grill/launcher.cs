using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("CookOS")]
[assembly: AssemblyProduct("CookOS")]
[assembly: AssemblyDescription("CookOS")]

/// <summary>
/// The CookOS app for the Start menu and Raycast, which only list real programs.
/// CookOS.exe runs `cook start`. The copy named "Stop CookOS.exe" runs `cook stop`.
/// </summary>
static class Launcher
{
    [STAThread]
    static int Main()
    {
        string exe = Application.ExecutablePath;
        string root = Path.GetDirectoryName(Path.GetDirectoryName(exe));
        string verb = Path.GetFileName(exe).StartsWith("Stop", StringComparison.OrdinalIgnoreCase) ? "stop" : "start";
        string pwsh = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\WindowsApps\pwsh.exe");
        // The result goes through a file. CookBar would hold a pipe open for as long as it runs.
        string note = Path.GetTempFileName();
        try
        {
            string script = Path.Combine(root, @"grill\cook.ps1").Replace("'", "''");
            string command = "try { $m = & '" + script + "' " + verb + " } catch { $m = $_.Exception.Message; $bad = 1 }; " +
                             "Set-Content -LiteralPath '" + note.Replace("'", "''") + "' $m; exit [int]$bad";
            var info = new ProcessStartInfo(File.Exists(pwsh) ? pwsh : "pwsh.exe",
                "-NoLogo -NoProfile -NonInteractive -Command \"" + command + "\"") { UseShellExecute = false, CreateNoWindow = true };
            info.EnvironmentVariables.Remove("NO_COLOR");
            int code;
            using (Process p = Process.Start(info)) { p.WaitForExit(); code = p.ExitCode; }
            string said = File.ReadAllText(note).Trim();
            bool running = Process.GetProcessesByName("CookBar").Length > 0;
            if (code != 0 || (verb == "start" && !running) || (verb == "stop" && running))
                MessageBox.Show(said.Length > 0 ? said : "CookOS could not " + verb + ".", "CookOS", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return code;
        }
        catch (Exception e)
        {
            MessageBox.Show("CookOS could not " + verb + ".\n\n" + e.Message, "CookOS", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
        finally { File.Delete(note); }
    }
}
