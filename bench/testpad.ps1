# A harmless practice window. Its buttons do nothing except log the time they were clicked.
# Log: results\testpad.log   (one line per event: unix milliseconds, tab, what happened)
param([string]$Log = (Join-Path $PSScriptRoot '..\results\testpad.log'))
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace U -Name W -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n); [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);'
[Windows.Forms.Application]::EnableVisualStyles()
function Write-Event([string]$t) { $label.Text = "Last: $t"; [IO.File]::AppendAllText($Log, "$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())`t$t`r`n") }
$f = New-Object Windows.Forms.Form -Property @{ Text = 'AI test pad'; Width = 1100; Height = 760; StartPosition = 'CenterScreen'; Font = New-Object Drawing.Font('Segoe UI', 11) }
$label = New-Object Windows.Forms.Label -Property @{ Left = 30; Top = 640; Width = 1000; Height = 40; Text = 'Last: nothing yet' }
$f.Controls.Add($label)
$names = 'Red button', 'Blue button', 'Save draft', 'Open calendar', 'Start timer', 'Night mode', 'Play music', 'Refresh', 'Help'
for ($i = 0; $i -lt $names.Count; $i++) {
  $b = New-Object Windows.Forms.Button -Property @{ Text = $names[$i]; Width = 260; Height = 90; Left = 50 + ($i % 3) * 330; Top = 50 + [math]::Floor($i / 3) * 140 }
  if ($i -eq 0) { $b.BackColor = 'IndianRed'; $b.ForeColor = 'White' }; if ($i -eq 1) { $b.BackColor = 'RoyalBlue'; $b.ForeColor = 'White' }
  $b.Add_Click({ Write-Event "clicked $($this.Text)" }); $f.Controls.Add($b)
}
$t = New-Object Windows.Forms.TextBox -Property @{ Left = 50; Top = 500; Width = 920; AccessibleName = 'Notes' }
$t.Add_TextChanged({ Write-Event "typed $($this.Text)" }); $f.Controls.Add($t)
$f.TopMost = $true
# A process started hidden also hides its first window, so show it explicitly. The log says whether it can really be seen.
$f.Add_Shown({ [void][U.W]::ShowWindow($f.Handle, 5); $f.Activate(); Write-Event "opened, visible: $([U.W]::IsWindowVisible($f.Handle))" })
[void]$f.ShowDialog()
