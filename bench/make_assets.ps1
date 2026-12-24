# Draws a fake settings window with known button positions. No real screen content is used.
param([string]$Out = "$PSScriptRoot\assets")
Add-Type -AssemblyName System.Drawing
$W = 1440; $H = 900
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(243,243,243))
$ink  = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(32,32,32))
$white= [System.Drawing.Brushes]::White
$blue = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(0,95,184))
$side = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(230,230,230))
$pen  = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(190,190,190))
$f = New-Object System.Drawing.Font 'Segoe UI', 11
$fb= New-Object System.Drawing.Font 'Segoe UI', 20, ([System.Drawing.FontStyle]::Bold)
$fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment='Center'; $fmt.LineAlignment='Center'
$t = New-Object System.Collections.ArrayList
function Add-Target($ask,$x,$y,$w,$h){ [void]$t.Add([ordered]@{ ask=$ask; box=@($x,$y,($x+$w),($y+$h)) }) }
$g.FillRectangle($side,0,0,260,$H)
$g.DrawString('Settings',$fb,$ink,24,20)
$i=0
foreach($n in 'System','Bluetooth and devices','Network','Personalization','Apps','Accounts','Privacy','Windows Update'){
  $y=90+$i*48; $g.DrawString($n,$f,$ink,56,($y+9)); $g.DrawEllipse($pen,26,($y+10),18,18)
  if($n -in 'Network','Privacy'){ Add-Target "the $n item in the left sidebar" 8 $y 244 40 }
  $i++ }
$g.DrawString('Display',$fb,$ink,300,24)
$rows='Brightness','Night light','HDR','Scale','Resolution','Orientation'
$i=0
foreach($r in $rows){
  $y=100+$i*78; $g.FillRectangle($white,300,$y,1090,64); $g.DrawRectangle($pen,300,$y,1090,64); $g.DrawString($r,$f,$ink,324,($y+20))
  if($r -in 'Night light','HDR'){
    $on = $r -eq 'HDR'
    if($on){ $g.FillRectangle($blue,1320,($y+22),44,20); $g.FillEllipse($white,1345,($y+24),16,16) } else { $g.DrawRectangle($pen,1320,($y+22),44,20); $g.FillEllipse($ink,1323,($y+24),16,16) }
    Add-Target "the toggle switch for $r" 1310 ($y+12) 64 40 }
  if($r -eq 'Night light'){ $g.DrawRectangle($pen,1180,($y+16),110,32); $g.DrawString('Turn on now',$f,$ink,(New-Object System.Drawing.RectangleF 1180,($y+16),110,32),$fmt); Add-Target "the Turn on now button" 1180 ($y+16) 110 32 }
  if($r -in 'Scale','Resolution','Orientation'){ $g.DrawRectangle($pen,1180,($y+16),184,32); $g.DrawString(@{Scale='150%';Resolution='2560 x 1600';Orientation='Landscape'}[$r],$f,$ink,1192,($y+20)); $g.DrawString('v',$f,$ink,1344,($y+19)); Add-Target "the $r dropdown" 1180 ($y+16) 184 32 }
  $i++ }
$g.DrawRectangle($pen,1130,820,120,38); $g.DrawString('Cancel',$f,$ink,(New-Object System.Drawing.RectangleF 1130,820,120,38),$fmt); Add-Target 'the Cancel button' 1130 820 120 38
$g.FillRectangle($blue,1270,820,120,38); $g.DrawString('Apply',$f,$white,(New-Object System.Drawing.RectangleF 1270,820,120,38),$fmt); Add-Target 'the Apply button' 1270 820 120 38
$g.DrawString('x',$f,$ink,1408,8); Add-Target 'the close window x in the top right corner' 1396 2 40 34
$enc=[System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()|Where-Object MimeType -eq 'image/jpeg'
$p=New-Object System.Drawing.Imaging.EncoderParameters 1; $p.Param[0]=[System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality,[long]80)
$bmp.Save("$Out\settings_1440.jpg",$enc,$p)
$s=New-Object System.Drawing.Bitmap $bmp,960,600; $s.Save("$Out\settings_960.jpg",$enc,$p); $s.Dispose()
[ordered]@{ width=$W; height=$H; targets=$t } | ConvertTo-Json -Depth 5 | Set-Content "$Out\settings.json" -Encoding ascii
$g.Dispose(); $bmp.Dispose()
Get-ChildItem $Out | Select-Object Name,Length
