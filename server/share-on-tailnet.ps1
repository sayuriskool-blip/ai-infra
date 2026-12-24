# Lets your own Tailscale devices reach Ollama on this PC. Run after signing in to Tailscale.
# Ollama itself stays on 127.0.0.1, and no firewall rule or public port is created.
# Undo: tailscale serve --tcp=11434 off
$s = tailscale status --json | ConvertFrom-Json
if ($s.BackendState -ne 'Running') { Write-Host "Tailscale is '$($s.BackendState)'. Sign in first, then run this again."; exit 1 }
tailscale set --unattended=true            # stay connected when nobody is logged in
tailscale set --accept-routes=false        # never let another device change this PC's routes
tailscale serve --bg --tcp=11434 tcp://127.0.0.1:11434
if ($LASTEXITCODE) { Write-Host 'Could not share the port; see the message above.'; exit 1 }
tailscale serve status
Write-Host "Ready. Address for other devices: http://$($s.Self.TailscaleIPs[0]):11434"
