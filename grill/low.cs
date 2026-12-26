// Runs what Oven asks for at low integrity. grill/ssh.ps1 builds this, labels the program low, and makes sshd start it
// for every Oven connection. Windows then keeps everything started from here from changing anything that is not
// labelled low too, whatever a folder's permissions say. The one folder that is, is the home given here.
using System;
using System.Diagnostics;
using System.IO;

static class Low
{
    static int Main(string[] args)
    {
        string home = args[0];
        var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe")) { UseShellExecute = false, WorkingDirectory = home };
        // The command stays in a variable until here, so no shell with more rights ever reads it.
        string asked = Environment.GetEnvironmentVariable("SSH_ORIGINAL_COMMAND");
        info.Arguments = string.IsNullOrEmpty(asked) ? "/d" : "/d /s /c \"" + asked + "\"";
        // Programs keep caches and settings in the account's profile, which they cannot write from here.
        string[,] folders = {
            { "TEMP", "tmp" }, { "TMP", "tmp" }, { "APPDATA", "appdata" }, { "LOCALAPPDATA", "localappdata" },
            { "UV_CACHE_DIR", @"cache\uv" }, { "UV_TOOL_DIR", @"cache\uv-tools" }, { "PIP_CACHE_DIR", @"cache\pip" },
            { "XDG_CACHE_HOME", "cache" }, { "HF_HOME", @"cache\huggingface" }, { "TORCH_HOME", @"cache\torch" },
            { "CUDA_CACHE_PATH", @"cache\cuda" }, { "OPTIX_CACHE_PATH", @"cache\optix" }, { "BLENDER_USER_RESOURCES", "blender" } };
        for (int i = 0; i < folders.GetLength(0); i++)
        {
            string folder = Path.Combine(home, folders[i, 1]);
            Directory.CreateDirectory(folder);
            info.EnvironmentVariables[folders[i, 0]] = folder;
        }
        info.EnvironmentVariables["USERPROFILE"] = home;
        info.EnvironmentVariables["HOME"] = home;
        using (Process started = Process.Start(info))
        {
            started.WaitForExit();
            return started.ExitCode;
        }
    }
}
