# Does Opensky's bar stay put? Presses the real shortcut and checks the window, the microphone and the cursor.
# Warn the person first: the bar opens and closes and the microphone is on for a moment.
$exe = "$env:LOCALAPPDATA\Programs\opensky\Opensky.exe"
Add-Type @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class Bar {
  [DllImport("user32.dll")] static extern bool EnumWindows(EP f, IntPtr l); delegate bool EP(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr x);
  [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
  struct R { public int l, t, r, b; }
  public static HashSet<uint> Pids = new HashSet<uint>(); static IntPtr bar; static Dictionary<IntPtr, bool> seen = new Dictionary<IntPtr, bool>();
  public static List<string> Log = new List<string>(); static Stopwatch sw = Stopwatch.StartNew(); static volatile bool run; public static int Hides, Shows;
  public static void Start() { SetProcessDPIAware(); run = true; new Thread(() => { while (run) { Look(); Thread.Sleep(2); } }) { IsBackground = true }.Start(); }
  public static void End() { run = false; }
  public static bool Visible() { lock (Log) return IsWindowVisible(bar); }
  static void Look() { EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (!Pids.Contains(p)) return true; R r; GetWindowRect(h, out r); int w = r.r - r.l, t = r.b - r.t;
      if (w < 250 || w > 1000 || t < 40 || t > 900) return true; bool v = IsWindowVisible(h), was; lock (Log) { if (!seen.TryGetValue(h, out was)) { seen[h] = v; return true; }
      if (v != was) { seen[h] = v; bar = h; if (v) Shows++; else Hides++; Log.Add(sw.ElapsedMilliseconds + " ms " + (v ? "shown" : "hidden")); } } return true; }, IntPtr.Zero); }
  public static bool Mine() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return Pids.Contains(p); }
  static void K(byte vk, bool up) { keybd_event(vk, 0, up ? 2u : 0u, UIntPtr.Zero); }
  public static void Press(int holdMs) { K(0x11, false); K(0x20, false); int t = 0; if (holdMs > 500) { Thread.Sleep(500); t = 500; while (t < holdMs) { K(0x20, false); Thread.Sleep(33); t += 33; } } else Thread.Sleep(60); K(0x20, true); K(0x11, true); }
  public static bool Type(string s) { foreach (char c in s) { if (!Mine()) return false; byte vk = c == '\n' ? (byte)0x0D : (byte)char.ToUpper(c); K(vk, false); Thread.Sleep(12); K(vk, true); Thread.Sleep(18); } return true; }
  public static string Take() { lock (Log) { string s = "vanished " + Hides + "x, appeared " + Shows + "x   [" + string.Join(", ", Log) + "]"; Log.Clear(); Hides = Shows = 0; sw.Restart(); return s; } }
}
'@
Get-Process opensky -ErrorAction SilentlyContinue | Where-Object Path -eq $exe | ForEach-Object { [void][Bar]::Pids.Add([uint32]$_.Id) }
if (-not [Bar]::Pids.Count) { 'Opensky is not running'; exit 1 }
function Close-Bar { Start-Process $exe '--stop' -Wait; Start-Sleep -Milliseconds 700 }
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDE {}
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IEnum { int EnumAudioEndpoints(int flow, int mask, out IColl c); int GetDefaultAudioEndpoint(int flow, int role, out IDev d); }
[ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IColl { int GetCount(out uint n); int Item(uint i, out IDev d); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDev { int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IMgr { int A(); int B(); int GetSessionEnumerator(out ISess s); }
[ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface ISess { int GetCount(out int n); int GetSession(int i, [MarshalAs(UnmanagedType.IUnknown)] out object s); }
[ComImport, Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface ICtl { int GetState(out int s); int a(); int b(); int c(); int d(); int e(); int f(); int g(); int h(); int i(); int j(); int GetProcessId(out uint p); }
public static class MicUse { public static uint[] Active() { var r = new List<uint>(); IColl c; ((IEnum)new MMDE()).EnumAudioEndpoints(1, 1, out c); uint n; c.GetCount(out n);
  for (uint i = 0; i < n; i++) { IDev d; c.Item(i, out d); var g = typeof(IMgr).GUID; object o; d.Activate(ref g, 23, IntPtr.Zero, out o); ISess s; ((IMgr)o).GetSessionEnumerator(out s); int m; s.GetCount(out m);
    for (int k = 0; k < m; k++) { object x; s.GetSession(k, out x); var t = (ICtl)x; int st; t.GetState(out st); uint p; t.GetProcessId(out p); if (st == 1) r.Add(p); } } return r.ToArray(); } }
'@
function Mic { [bool]([MicUse]::Active() | Where-Object { [Bar]::Pids.Contains($_) }) }
function Show-State($what) { "{0,-44} visible={1,-5} microphone={2,-5} cursor stayed={3,-5} {4}" -f $what, [Bar]::Visible(), (Mic), ([Bar]::GetForegroundWindow() -eq $script:mine), [Bar]::Take() }
[Bar]::Start(); Start-Sleep -Milliseconds 300; Close-Bar; [void][Bar]::Take(); $script:mine = [Bar]::GetForegroundWindow()
foreach ($i in 1..3) {
  [Bar]::Press(60); Start-Sleep -Milliseconds 1800; Show-State "round ${i}: first press (should listen)"
  [Bar]::Press(60); Start-Sleep -Milliseconds 1800; Show-State "round ${i}: second press (nothing said: closes)"
  if ([Bar]::Visible()) { Start-Sleep 5; Show-State '  it heard something in the room, 5 s later' ; Close-Bar; [void][Bar]::Take() }
}
[Bar]::Press(1300); Start-Sleep -Milliseconds 1200; Show-State 'held for 1.3 s (should listen, no blinking)'
Close-Bar; Show-State 'closed'; [Bar]::End()
