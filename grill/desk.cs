// Lets Oven's jobs open windows nobody sees, which Chrome needs even when it is headless. grill/ssh.ps1 builds this and
// makes sshd start it for every Oven connection, and it starts low.exe. Windows gives each SSH login a window station and a
// desktop of its own, labelled for the login. Low integrity may not make a window there until both are labelled low too.
// That opens nothing else: your own desktop is in another session, and this account cannot label anything it does not own.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

static class Desk
{
    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr GetProcessWindowStation();
    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr GetThreadDesktop(uint thread);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern IntPtr OpenWindowStation(string name, bool inherit, uint access);
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern IntPtr OpenDesktop(string name, uint flags, bool inherit, uint access);
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool GetUserObjectInformation(IntPtr handle, int kind, StringBuilder text, int size, out int needed);
    [DllImport("user32.dll", SetLastError = true)] static extern bool SetUserObjectSecurity(IntPtr handle, ref uint what, byte[] descriptor);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool ConvertStringSecurityDescriptorToSecurityDescriptor(string text, uint revision, out IntPtr descriptor, out uint size);

    static string Name(IntPtr handle)
    {
        var name = new StringBuilder(256);
        int needed;
        if (!GetUserObjectInformation(handle, 2, name, name.Capacity * 2, out needed)) throw new Win32Exception();
        return name.ToString();
    }

    static void Lower(IntPtr handle)
    {
        if (handle == IntPtr.Zero) throw new Win32Exception();
        IntPtr text;
        uint size, label = 0x10;                                // LABEL_SECURITY_INFORMATION
        if (!ConvertStringSecurityDescriptorToSecurityDescriptor("S:(ML;;NW;;;LW)", 1, out text, out size)) throw new Win32Exception();
        var descriptor = new byte[size];
        Marshal.Copy(text, descriptor, 0, descriptor.Length);
        if (!SetUserObjectSecurity(handle, ref label, descriptor)) throw new Win32Exception();
    }

    static int Main(string[] args)
    {
        const uint WriteOwner = 0x80000;
        try
        {
            string station = Name(GetProcessWindowStation()), desktop = Name(GetThreadDesktop(GetCurrentThreadId()));
            Lower(OpenWindowStation(station, false, WriteOwner));
            Lower(OpenDesktop(desktop, 0, false, WriteOwner));
        }
        // Everything but Chrome works without it.
        catch (Win32Exception error) { Console.Error.WriteLine("Programs that need a window will not start: " + error.Message); }
        var info = new ProcessStartInfo(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "low.exe"), "\"" + args[0] + "\"") { UseShellExecute = false };
        using (Process started = Process.Start(info))
        {
            started.WaitForExit();
            return started.ExitCode;
        }
    }
}
