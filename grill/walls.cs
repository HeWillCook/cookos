// The part of Oven's network wall that Windows Firewall cannot build. The firewall leaves connections within this PC
// alone, and programs running as you listen there: GlazeWM takes commands on 127.0.0.1, among them one that runs any
// program. These filters go straight into the Windows Filtering Platform underneath the firewall, where they apply to
// those connections too. They stay after a restart. grill/ssh.ps1 adds and removes them.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace CookOS
{
    public static class Walls
    {
        static readonly Guid Sublayer = new Guid("fa0b375b-17b8-4a31-9258-5a721515e034");
        // connect out and accept in, for IPv4 and then IPv6
        static readonly Guid[] Filters = { new Guid("26dfdfbf-4375-4391-aa3c-99d343e63f29"), new Guid("e1d3b2ea-c420-4a35-a7a2-7be38c6a093d"),
                                           new Guid("d3a58103-7da1-403b-af18-7e0dacec1777"), new Guid("3376714a-f085-4ff6-98ac-089965d1f94f") };
        static readonly Guid[] Layers = { new Guid("c38d57d1-05a7-4c33-904f-7fbceee60e82"), new Guid("e1cd9fe7-f4b5-4273-96c0-592e487b8650"),
                                          new Guid("4a72393b-319f-44bc-84c3-ba54dcb3b6b4"), new Guid("a3b42c97-9f04-4672-b87e-cee9c483257f") };
        static readonly Guid User = new Guid("af043a0a-b34d-4f86-979c-c90371af6e66");
        static readonly Guid RemoteAddress = new Guid("b235ae9a-1d64-49b8-a44c-5ff3d9095045");

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Display { public string Name, Description; }
        [StructLayout(LayoutKind.Sequential)] struct Blob { public uint Size; public IntPtr Data; }
        [StructLayout(LayoutKind.Sequential)] struct Value { public uint Type; public IntPtr Data; }
        [StructLayout(LayoutKind.Sequential)] struct Condition { public Guid Field; public uint Match; public Value Value; }
        [StructLayout(LayoutKind.Sequential)] struct Action { public uint Type; public Guid Callout; }
        [StructLayout(LayoutKind.Sequential)] struct SublayerData { public Guid Key; public Display Display; public uint Flags; public IntPtr Provider; public Blob Data; public ushort Weight; }
        [StructLayout(LayoutKind.Sequential)] struct Filter
        {
            public Guid Key; public Display Display; public uint Flags; public IntPtr Provider; public Blob Data; public Guid Layer, Sublayer;
            public Value Weight; public uint Conditions; public IntPtr Condition; public Action Action; public ulong Context1, Context2;
            public IntPtr Reserved; public ulong Id; public Value Effective;
        }

        const string Dll = "fwpuclnt.dll";
        [DllImport(Dll)] static extern uint FwpmEngineOpen0(IntPtr server, uint authentication, IntPtr identity, IntPtr session, out IntPtr engine);
        [DllImport(Dll)] static extern uint FwpmEngineClose0(IntPtr engine);
        [DllImport(Dll)] static extern uint FwpmTransactionBegin0(IntPtr engine, uint flags);
        [DllImport(Dll)] static extern uint FwpmTransactionCommit0(IntPtr engine);
        [DllImport(Dll)] static extern uint FwpmSubLayerAdd0(IntPtr engine, ref SublayerData sublayer, IntPtr security);
        [DllImport(Dll)] static extern uint FwpmSubLayerDeleteByKey0(IntPtr engine, ref Guid key);
        [DllImport(Dll)] static extern uint FwpmFilterAdd0(IntPtr engine, ref Filter filter, IntPtr security, out ulong id);
        [DllImport(Dll)] static extern uint FwpmFilterDeleteByKey0(IntPtr engine, ref Guid key);

        /// <summary>The sizes Windows expects on 64 bits are 40, 72 and 200.</summary>
        public static string Sizes()
        {
            return Marshal.SizeOf(typeof(Condition)) + " " + Marshal.SizeOf(typeof(SublayerData)) + " " + Marshal.SizeOf(typeof(Filter));
        }

        /// <summary>
        /// Stops the account named by the security descriptor from connecting to, or being reached from, the IPv4 ranges
        /// given, and from using IPv6 at all.
        /// </summary>
        public static void Add(byte[] account, string[] ranges)
        {
            var memory = new List<IntPtr>();
            IntPtr engine = Open();
            try
            {
                Check(FwpmTransactionBegin0(engine, 0), "begin");      // All of it or nothing.
                Delete(engine);
                var sublayer = new SublayerData { Key = Sublayer, Flags = 1, Weight = 0xFFFF };
                sublayer.Display.Name = "CookOS: keeps Oven in";
                Check(FwpmSubLayerAdd0(engine, ref sublayer, IntPtr.Zero), "add the sublayer");

                IntPtr descriptor = Keep(memory, account.Length);
                Marshal.Copy(account, 0, descriptor, account.Length);
                var who = new Condition { Field = User, Value = new Value { Type = 14, Data = Pointer(memory, new Blob { Size = (uint)account.Length, Data = descriptor }) } };

                for (int layer = 0; layer < Layers.Length; layer++)
                {
                    var conditions = new List<Condition> { who };
                    if (layer < 2)
                        foreach (string range in ranges)               // Conditions on one field mean any of them.
                            conditions.Add(new Condition { Field = RemoteAddress, Value = new Value { Type = 0x100, Data = Range(memory, range) } });
                    int size = Marshal.SizeOf(typeof(Condition));
                    IntPtr list = Keep(memory, size * conditions.Count);
                    for (int i = 0; i < conditions.Count; i++) Marshal.StructureToPtr(conditions[i], IntPtr.Add(list, i * size), false);

                    // Persistent, and no later rule may permit what this blocks.
                    var filter = new Filter { Key = Filters[layer], Flags = 0x1 | 0x8, Layer = Layers[layer], Sublayer = Sublayer, Conditions = (uint)conditions.Count, Condition = list };
                    filter.Display.Name = "CookOS: oven";
                    filter.Action.Type = 0x1001;                       // Block.
                    ulong id;
                    Check(FwpmFilterAdd0(engine, ref filter, IntPtr.Zero, out id), "add a filter");
                }
                Check(FwpmTransactionCommit0(engine), "commit");
            }
            finally
            {
                FwpmEngineClose0(engine);                              // Drops a transaction that was not committed.
                foreach (IntPtr block in memory) Marshal.FreeHGlobal(block);
            }
        }

        public static void Remove()
        {
            IntPtr engine = Open();
            try { Delete(engine); }
            finally { FwpmEngineClose0(engine); }
        }

        static IntPtr Open()
        {
            IntPtr engine;
            Check(FwpmEngineOpen0(IntPtr.Zero, 10, IntPtr.Zero, IntPtr.Zero, out engine), "open the filtering engine");
            return engine;
        }

        static void Delete(IntPtr engine)
        {
            foreach (Guid filter in Filters) { Guid key = filter; Gone(FwpmFilterDeleteByKey0(engine, ref key), "remove a filter"); }
            Guid sublayer = Sublayer;
            Gone(FwpmSubLayerDeleteByKey0(engine, ref sublayer), "remove the sublayer");
        }

        static IntPtr Range(List<IntPtr> memory, string range)
        {
            string[] parts = range.Split('/');
            byte[] bytes = System.Net.IPAddress.Parse(parts[0]).GetAddressBytes();
            int bits = parts.Length > 1 ? int.Parse(parts[1]) : 32;
            IntPtr block = Keep(memory, 8);                            // Address, then mask.
            Marshal.WriteInt32(block, 0, bytes[0] << 24 | bytes[1] << 16 | bytes[2] << 8 | bytes[3]);
            Marshal.WriteInt32(block, 4, bits == 0 ? 0 : unchecked((int)(0xFFFFFFFFu << (32 - bits))));
            return block;
        }

        static IntPtr Keep(List<IntPtr> memory, int size) { IntPtr block = Marshal.AllocHGlobal(size); memory.Add(block); return block; }
        static IntPtr Pointer<T>(List<IntPtr> memory, T value) { IntPtr block = Keep(memory, Marshal.SizeOf(typeof(T))); Marshal.StructureToPtr(value, block, false); return block; }
        static void Check(uint code, string what) { if (code != 0) throw new InvalidOperationException("Could not " + what + ": 0x" + code.ToString("X8")); }
        static void Gone(uint code, string what) { if (code != 0x80320003 && code != 0x80320007) Check(code, what); }   // Not there is fine.
    }
}
