# Links this PC's T3 Code with another of your computers, both ways, with full access, over Tailscale. Run it on both computers.
#   link-t3.ps1 -Send sayuriducktop                      make a one-time code for that computer and send it over Tailscale
#   link-t3.ps1 -Link snowball                       use the code that arrived from that computer and link to it
# Codes work once, last 15 minutes, and are never shown or logged. Undo: t3 environment unlink, or Settings > Sharing & access.
param([string]$Send, [string]$Link)
$t3 = @("$HOME\.local\bin\t3.cmd", "$HOME\.t3\bin\t3.cmd") | Where-Object { Test-Path $_ } | Select-Object -First 1
$ts = 'C:\Program Files\Tailscale\tailscale.exe'
if ($Send) {
    $me = $env:COMPUTERNAME.ToLower(); $f = "$env:TEMP\t3-link-$me.txt"
    $made = (& $t3 auth pairing create --ttl 15m --label "link from $Send" --json | Out-String) | ConvertFrom-Json
    $code = @($made.credential, $made.token, $made.code, $made.pairingCode) | Where-Object { $_ } | Select-Object -First 1
    if (-not $code) { "no code found; fields: $($made.PSObject.Properties.Name -join ', ')"; exit 1 }
    [IO.File]::WriteAllText($f, $code); & $ts file cp $f "${Send}:"; "code sent to ${Send}: $($LASTEXITCODE -eq 0)"; Remove-Item $f
}
if ($Link) {
    $in = "$env:TEMP\t3-link-in"; New-Item -ItemType Directory -Force $in | Out-Null; & $ts file get --conflict=overwrite $in 2>$null
    $f = Get-ChildItem $in, "$HOME\Downloads" -Filter 't3-link-*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
    if (-not $f) { 'no code has arrived'; exit 1 }
    $code = (Get-Content $f.FullName -Raw).Trim(); Remove-Item $f.FullName
    # T3 accepts plain http only for a full Tailscale name (*.ts.net), where Tailscale already encrypts it.
    $peer = ((& $ts status --json | Out-String) | ConvertFrom-Json).Peer.PSObject.Properties.Value | Where-Object { $_.DNSName -like "$Link.*" } | Select-Object -First 1
    if (-not $peer) { "$Link is not on your Tailscale network"; exit 1 }
    $url = "http://$($peer.DNSName.TrimEnd('.')):3773"
    (& $t3 environment link $url --pairing-code $code --access full-access 2>&1 | Out-String).Replace($code, '<code>')
}
if (-not $Send -and -not $Link) { & $t3 environment list }
