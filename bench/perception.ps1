# Compares two ways of "seeing" a window: Windows UI Automation (names and positions of controls)
# versus a screenshot. Prints timings and counts only; no names, text or images are kept.
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Fg { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[void][Fg]::SetProcessDPIAware()
function Median($xs) { ($xs | Sort-Object)[[int][math]::Floor($xs.Count/2)] }
$A = [System.Windows.Automation.AutomationElement]
$cr = New-Object System.Windows.Automation.CacheRequest
foreach ($p in $A::NameProperty,$A::ControlTypeProperty,$A::BoundingRectangleProperty,$A::IsEnabledProperty,$A::IsOffscreenProperty) { $cr.Add($p) }
$cr.TreeFilter = [System.Windows.Automation.Automation]::ControlViewCondition
$cond = New-Object System.Windows.Automation.AndCondition (New-Object System.Windows.Automation.PropertyCondition($A::IsControlElementProperty,$true)),(New-Object System.Windows.Automation.PropertyCondition($A::IsOffscreenProperty,$false))
$wins = @{ foreground = $A::FromHandle([Fg]::GetForegroundWindow()) }
$tray = $A::RootElement.FindFirst('Children',(New-Object System.Windows.Automation.PropertyCondition($A::ClassNameProperty,'Shell_TrayWnd'))); if ($tray) { $wins.taskbar = $tray }
foreach ($k in $wins.Keys) { $ts=@(); $n=0
  foreach ($i in 1..5) { $sw=[Diagnostics.Stopwatch]::StartNew(); $c=$cr.Activate(); try { $n=$wins[$k].FindAll('Descendants',$cond).Count } finally { $c.Dispose() }; $ts+=$sw.Elapsed.TotalMilliseconds }
  "UI Automation, ${k}: $n controls, median $([math]::Round((Median $ts))) ms, first $([math]::Round($ts[0])) ms" }
$b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$enc=[System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()|Where-Object MimeType -eq 'image/jpeg'
$ep=New-Object System.Drawing.Imaging.EncoderParameters 1; $ep.Param[0]=[System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality,[long]75)
foreach ($w in $b.Width,1440,960) { $cap=@();$en=@();$kb=0
  foreach ($i in 1..5) {
    $sw=[Diagnostics.Stopwatch]::StartNew(); $bmp=New-Object System.Drawing.Bitmap $b.Width,$b.Height; $g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location,[System.Drawing.Point]::Empty,$b.Size); $cap+=$sw.Elapsed.TotalMilliseconds
    $sw.Restart(); $o=$bmp; if ($w -ne $b.Width) { $o=New-Object System.Drawing.Bitmap $bmp,$w,([int]($b.Height*$w/$b.Width)) }
    $ms=New-Object IO.MemoryStream; $o.Save($ms,$enc,$ep); $kb=$ms.Length/1KB; $en+=$sw.Elapsed.TotalMilliseconds
    $ms.Dispose(); $g.Dispose(); if ($o -ne $bmp) { $o.Dispose() }; $bmp.Dispose() }
  "Screenshot at ${w}px wide (screen $($b.Width)x$($b.Height)): capture $([math]::Round((Median $cap))) ms + shrink and JPEG $([math]::Round((Median $en))) ms, $([math]::Round($kb)) KB" }
