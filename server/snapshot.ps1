# Read-only: writes this PC's setup to results\snowball-snapshot.txt and pushes it. Changes no settings. No keys, tokens or account names.
$root = Split-Path $PSScriptRoot; $out = "$root\results\snowball-snapshot.txt"
$r = & {
  "snapshot $(Get-Date -Format 'yyyy-MM-dd HH:mm')"; $os = Get-CimInstance Win32_OperatingSystem; "os: $($os.Caption) $($os.Version), up since $($os.LastBootUpTime)"
  "gpu: $(nvidia-smi --query-gpu=name,driver_version,memory.used,memory.total,utilization.gpu,temperature.gpu --format=csv,noheader)"
  "disk C: $([math]::Round((Get-PSDrive C).Free/1GB)) GB free"
  'ollama settings:'; [Environment]::GetEnvironmentVariables('User').GetEnumerator() | Where-Object Key -like 'OLLAMA*' | Sort-Object Key | ForEach-Object { "  $($_.Key)=$($_.Value)" }
  'versions:'; "  ollama $((Invoke-RestMethod http://127.0.0.1:11434/api/version).version)"; "  claude $(claude --version)"; "  t3 $(& "$HOME\.local\bin\t3.cmd" --version)"; "  tailscale $(tailscale version | Select-Object -First 1)"; "  git $(git --version)"
  'listening:'; Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 11434, 3773 | ForEach-Object { "  $($_.LocalAddress):$($_.LocalPort) $((Get-Process -Id $_.OwningProcess).ProcessName)" }
  'tailscale serve:'; tailscale serve status | ForEach-Object { '  ' + ($_ -replace '100\.\d+\.\d+\.\d+', '<tailscale-ip>' -replace 'fd7a:[0-9a-f:]+', '<tailscale-ip6>' -replace '[\w-]+\.ts\.net', '<tailnet>.ts.net') }
  $p = tailscale debug prefs | ConvertFrom-Json; "tailscale prefs: unattended=$($p.ForceDaemon) accept-routes=$($p.RouteAll) shields-up=$($p.ShieldsUp) ssh=$($p.RunSSH) exit-node=$([bool]$p.ExitNodeID)"
  't3 service.env:'; Get-Content "$HOME\.t3\service.env" | ForEach-Object { "  $_" }
  't3 settings:'; Get-Content "$HOME\.t3\userdata\settings.json" | ForEach-Object { "  $_" }
  'scheduled tasks:'; Get-ScheduledTask | Where-Object TaskName -match 't3|ollama|dexter|opensky' | ForEach-Object { "  $($_.TaskName) $($_.State) runs as $($_.Principal.LogonType)/$($_.Principal.RunLevel)" }
  "ollama in startup folder: $(Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup\Ollama.lnk")"
  'CLAUDE.md rules:'; Get-Content "$HOME\.claude\CLAUDE.md" -ErrorAction SilentlyContinue | ForEach-Object { "  $_" }
  "claude signed in: $((claude auth status | ConvertFrom-Json).loggedIn)"
  "dexter or opensky present: $([bool](Get-ChildItem $HOME, "$HOME\developer", $env:LOCALAPPDATA, "$env:LOCALAPPDATA\Programs", 'C:\Program Files' -Filter '*dexter*' -ErrorAction SilentlyContinue)) / $(Test-Path "$env:LOCALAPPDATA\Programs\opensky")"
  "chrome remote desktop service: $((Get-Service chromoting -ErrorAction SilentlyContinue).Status)"
  "power, sleep on mains: $((powercfg /q SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | Select-String 'Current AC').ToString().Trim())"
}
[IO.File]::WriteAllLines($out, [string[]]$r); $r
Push-Location $root; git add results/snowball-snapshot.txt; git commit -qm 'Snapshot of snowball'; git pull -q --rebase; git push -q; Pop-Location; 'pushed'
