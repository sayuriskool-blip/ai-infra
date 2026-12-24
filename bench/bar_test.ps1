# Does Opensky's bar stay put? Presses the real shortcut, types one harmless question, and counts how often the bar disappears.
# Warn the person first: the bar opens and closes and the microphone is on for a moment. It types only while the bar has the keyboard.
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
$mine = [Bar]::GetForegroundWindow(); [Bar]::Start(); Start-Sleep -Milliseconds 300; Close-Bar; [void][Bar]::Take()
[Bar]::Press(60); Start-Sleep -Milliseconds 1500; "one press opens it:            visible=$([Bar]::Visible())  $([Bar]::Take())"
[void][Bar]::SetForegroundWindow($mine); Start-Sleep -Milliseconds 400; [void][Bar]::Take()
[Bar]::Press(60); Start-Sleep -Milliseconds 900; "second press, after a click elsewhere, closes it: closed=$(-not [Bar]::Visible())  $([Bar]::Take())"; Close-Bar; [void][Bar]::Take()
[Bar]::Press(1300); Start-Sleep -Milliseconds 900; "held for 1.3 s:                visible=$([Bar]::Visible())  $([Bar]::Take())"; Close-Bar; [void][Bar]::SetForegroundWindow($mine); Start-Sleep -Milliseconds 700; [void][Bar]::Take()
[Bar]::Press(60); Start-Sleep -Milliseconds 700; [void][Bar]::Take(); $typed = [Bar]::Type("what is two plus two`n"); Start-Sleep -Milliseconds 9000
"one typed question (typed=$typed): $([Bar]::Take())"; Close-Bar; [Bar]::End(); [void][Bar]::SetForegroundWindow($mine)
