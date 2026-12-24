# Points Opensky at the 4090 PC through the relay, using its Ollama mode (replies are forced into a valid format).
# Setup's own "Connect your own server" also works, but was slower and sometimes got malformed replies.
# Run client\install-relay.ps1 first. Change model: -Model qwen3-vl:4b-instruct (a little faster, slightly less accurate)
# Approvals: 'all' asks before every click and keystroke. Opensky's own default, 'matters', let a small model press a button
# when it was only asked a question (2026-12-23), so keep 'all' until routing is in front of it.
param([string]$Model = 'qwen3-vl:8b-instruct', [ValidateSet('all', 'matters')][string]$Ask = 'all')
$exe = Join-Path $env:LOCALAPPDATA 'Programs\opensky\Opensky.exe'
$file = Join-Path $env:APPDATA 'Opensky\preferences.json'
if (-not (Test-Path $file)) { Write-Host 'Open Opensky once first, then run this again.'; exit 1 }
$port = [Environment]::GetEnvironmentVariable('OPENSKY_OLLAMA_PORT', 'User')
if (-not $port) { Write-Host 'Run client\install-relay.ps1 first.'; exit 1 }
$have = (Invoke-RestMethod "http://127.0.0.1:$port/api/tags" -TimeoutSec 10).models.name
if ($have -notcontains $Model) { Write-Host "$Model is not on the PC. It has: $($have -join ', ')"; exit 1 }
Get-Process opensky -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep 2
Copy-Item $file "$file.bak" -Force
$p = Get-Content $file -Raw | ConvertFrom-Json
$models = if ($p.models) { $p.models } else { [pscustomobject]@{} }
$models | Add-Member ollama $Model -Force
$p | Add-Member provider 'ollama' -Force
$p | Add-Member models $models -Force
$p | Add-Member onboarded $true -Force
$p | Add-Member reviewMode $Ask -Force
$p | Add-Member asksLess $true -Force   # keeps 'all'; without this Opensky resets it to 'matters'
[IO.File]::WriteAllText($file, ($p | ConvertTo-Json -Compress -Depth 8))  # UTF-8 without BOM
explorer.exe (Join-Path ([Environment]::GetFolderPath('Programs')) 'Opensky.lnk')   # through Explorer, so it sees the port setting
Write-Host "Opensky now uses $Model on port $port, approvals: $($p.reviewMode)"
