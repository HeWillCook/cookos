using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace CookOS
{
    /// <summary>
    /// The graphics card, read through the library that comes with NVIDIA's driver, the one nvidia-smi uses.
    /// Load per app comes from the counters behind Task Manager.
    /// </summary>
    sealed class Graphics
    {
        public string Name = "", Driver = "";
        public long Total, Used;
        public int Load, Heat, Fan, Encode, Decode;    // Percent, except Heat in °C.
        public double Watts, WattLimit, Clock;         // Clock in GHz.

        IntPtr card;
        bool missing;

        /// <summary>Load and memory. False when there is no NVIDIA card or its driver is not answering.</summary>
        public bool Read()
        {
            if (missing) return false;
            try
            {
                if (card == IntPtr.Zero && !Find()) return false;
                LOAD load;
                MEMORY memory;
                if (nvmlDeviceGetUtilizationRates(card, out load) != 0 || nvmlDeviceGetMemoryInfo(card, out memory) != 0)
                {
                    card = IntPtr.Zero;                // The driver may be updating. Look for the card again next time.
                    nvmlShutdown();
                    return false;
                }
                Load = (int)load.Card;
                Total = (long)memory.Total;
                Used = (long)memory.Used;
                return true;
            }
            catch (DllNotFoundException) { missing = true; return false; }
        }

        bool Find()
        {
            if (nvmlInit_v2() != 0) return false;
            if (nvmlDeviceGetHandleByIndex_v2(0, out card) != 0) { card = IntPtr.Zero; nvmlShutdown(); return false; }
            var text = new StringBuilder(96);
            if (nvmlDeviceGetName(card, text, 96) == 0) Name = text.ToString().Replace("NVIDIA ", "");
            if (nvmlSystemGetDriverVersion(text, 80) == 0) Driver = text.ToString();
            return true;
        }

        /// <summary>The readings only an open panel shows.</summary>
        public void ReadMore()
        {
            IntPtr c = card;
            if (c == IntPtr.Zero) return;
            uint v, period;
            if (nvmlDeviceGetTemperature(c, 0, out v) == 0) Heat = (int)v;
            if (nvmlDeviceGetFanSpeed(c, out v) == 0) Fan = (int)v;
            if (nvmlDeviceGetPowerUsage(c, out v) == 0) Watts = v / 1000.0;
            if (nvmlDeviceGetEnforcedPowerLimit(c, out v) == 0) WattLimit = v / 1000.0;
            if (nvmlDeviceGetClockInfo(c, 0, out v) == 0) Clock = v / 1000.0;
            if (nvmlDeviceGetEncoderUtilization(c, out v, out period) == 0) Encode = (int)v;
            if (nvmlDeviceGetDecoderUtilization(c, out v, out period) == 0) Decode = (int)v;
        }

        [StructLayout(LayoutKind.Sequential)] struct LOAD { public uint Card, Memory; }
        [StructLayout(LayoutKind.Sequential)] struct MEMORY { public ulong Total, Free, Used; }
        [DllImport("nvml.dll")] static extern int nvmlInit_v2();
        [DllImport("nvml.dll")] static extern int nvmlShutdown();
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetHandleByIndex_v2(uint index, out IntPtr card);
        [DllImport("nvml.dll", CharSet = CharSet.Ansi)] static extern int nvmlDeviceGetName(IntPtr card, StringBuilder text, uint size);
        [DllImport("nvml.dll", CharSet = CharSet.Ansi)] static extern int nvmlSystemGetDriverVersion(StringBuilder text, uint size);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetUtilizationRates(IntPtr card, out LOAD load);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetMemoryInfo(IntPtr card, out MEMORY memory);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetTemperature(IntPtr card, int sensor, out uint value);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetFanSpeed(IntPtr card, out uint value);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetPowerUsage(IntPtr card, out uint value);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetEnforcedPowerLimit(IntPtr card, out uint value);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetClockInfo(IntPtr card, int which, out uint value);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetEncoderUtilization(IntPtr card, out uint value, out uint period);
        [DllImport("nvml.dll")] static extern int nvmlDeviceGetDecoderUtilization(IntPtr card, out uint value, out uint period);
    }
}
