# Runs T3 Code in the background on this PC, reachable only from your own Tailscale devices. Safe to run again.
#   setup-t3code.ps1                        install, start, share
#   setup-t3code.ps1 -Pair sayuriducktop    also send a one-time pairing link to that device over Tailscale
# T3 Code stays on 127.0.0.1, so there is no firewall change and nothing is open to the campus network.
# Undo: tailscale serve --tcp=3773 off ; t3 service uninstall ; t3 uninstall
param([string]$Pair, [string]$Version = '0.1.17')
$port = 3773; $repo = Split-Path $PSScriptRoot; $t3 = "$HOME\.local\bin\t3.cmd"; $state = "$HOME\.t3\userdata"
function Say($m) { Write-Host "$(Get-Date -Format HH:mm:ss) $m" }
function Save($path, $text) { New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null; [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false)) }

if (-not (Test-Path $t3)) {
    Say "installing T3 Code $Version with its official installer, which checks the download's fingerprint"
    $env:T3CODE_VERSION = $Version; $f = "$env:TEMP\t3-install.ps1"
    Invoke-WebRequest https://t3.codes/install.ps1 -OutFile $f -UseBasicParsing
    powershell -NoProfile -ExecutionPolicy Bypass -File $f; Remove-Item $f
    if (-not (Test-Path $t3)) { Say 'T3 Code did not install'; exit 1 }
}
if (-not (Test-Path "$HOME\.t3\service.env")) { Save "$HOME\.t3\service.env" "T3CODE_HOST=127.0.0.1`nT3CODE_PORT=$port`n" }

# Agents ask before risky steps here: nobody can walk up to this PC and repair it.
$file = "$state\settings.json"; $s = if (Test-Path $file) { Get-Content $file -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
if (-not $s.defaultRuntimeMode) { $s | Add-Member defaultRuntimeMode 'auto' -Force; Save $file ($s | ConvertTo-Json -Depth 20) }
$rules = "$HOME\.claude\CLAUDE.md"; $old = if (Test-Path $rules) { Get-Content $rules -Raw } else { '' }
if ($old -notmatch 'Chrome Remote Desktop') {
    Save $rules ($old + @'

# This PC

Nobody is near this PC, and Chrome Remote Desktop is the only way to control its screen. Never do anything that could cut it off:
no reboot, shutdown, sleep or sign-out; no driver, BIOS, WSL or Hyper-V changes; no Wi-Fi, VPN, Tailscale or firewall changes.
Do not stop Ollama, Tailscale, T3 Code or Chrome Remote Desktop. If a task needs any of these, stop and ask the owner.
'@)
}

& $t3 service install
$ok = $false; foreach ($i in 1..60) { try { $ok = (Invoke-WebRequest "http://127.0.0.1:$port/" -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200 } catch {}; if ($ok) { break }; Start-Sleep 1 }
Say "answering on this PC: $ok"; if (-not $ok) { & $t3 service status; exit 1 }
Say "listening on: $((Get-NetTCPConnection -State Listen -LocalPort $port).LocalAddress -join ', ')"
tailscale serve --bg --tcp=$port "tcp://127.0.0.1:$port" | Out-Null
tailscale serve status
$p = & $t3 project add --title 'ai-infra (snowball)' $repo 2>&1 | Out-String; if ($p -match 'Added project|AlreadyExists') { Say 'project ai-infra is there' } else { $p }

if ($Pair) {
    $name = (tailscale status --json | ConvertFrom-Json).Self.HostName.ToLower(); $link = "$env:TEMP\t3-pair.txt"
    $made = & $t3 auth pairing create --ttl 15m --label $Pair --base-url "http://${name}:$port" --json
    Save $link ($made -join "`n"); tailscale file cp $link "${Pair}:"; Say "pairing link sent to ${Pair}: $($LASTEXITCODE -eq 0)"; Remove-Item $link
}
$c = claude auth status | ConvertFrom-Json; Say "claude signed in: $($c.loggedIn)   ollama: $((Invoke-WebRequest http://127.0.0.1:11434 -UseBasicParsing).StatusCode -eq 200)"
Say 'done'
