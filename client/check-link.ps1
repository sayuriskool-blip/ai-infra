# Checks the private link from a laptop to the GPU PC: direct or relayed, how fast, and which models answer.
param([string]$Server = 'snowball')
$s = tailscale status --json | ConvertFrom-Json
if ($s.BackendState -ne 'Running') { Write-Host "Tailscale is '$($s.BackendState)' on this laptop. Sign in first."; exit 1 }
$peer = $s.Peer.PSObject.Properties.Value | Where-Object { $_.HostName -eq $Server }
if (-not $peer) { Write-Host "$Server is not on this Tailscale network. Check that both use the same account."; exit 1 }
$ip = $peer.TailscaleIPs[0]
tailscale ping --c 8 $Server
try { $m = Invoke-RestMethod "http://${ip}:11434/api/tags" -TimeoutSec 8; Write-Host "Models: $($m.models.name -join ', ')"; Write-Host "Base URL: http://${ip}:11434" }
catch { Write-Host "Linked, but Ollama is not reachable: $($_.Exception.Message). Run server/share-on-tailnet.ps1 on $Server."; exit 1 }
