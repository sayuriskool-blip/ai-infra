# Starts client/relay.py now and at every sign-in, hidden, for this user only. No admin rights needed.
# Undo: powershell -ExecutionPolicy Bypass -File client\install-relay.ps1 -Remove
param([string]$Target = 'snowball:11434', [int]$Port = 11500, [switch]$Remove)
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'ai-infra relay.lnk'
Get-CimInstance Win32_Process -Filter "Name='pythonw.exe'" | Where-Object { $_.CommandLine -like '*ai-infra*relay.py*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
if ($Remove) { Remove-Item $lnk -ErrorAction SilentlyContinue; [Environment]::SetEnvironmentVariable('OPENSKY_OLLAMA_PORT', $null, 'User'); Write-Host 'Relay removed.'; exit }
$base = & py -3 -c 'import sys;print(sys.base_prefix)' 2>$null   # no double quotes: PowerShell 5 strips them
$py = if ($base) { Join-Path $base 'pythonw.exe' }
if (-not $py -or -not (Test-Path $py)) { Write-Host 'Python 3 is needed: winget install Python.Python.3.14'; exit 1 }
$relay = Join-Path $PSScriptRoot 'relay.py'
$log = Join-Path $PSScriptRoot 'relay.log'   # times and question/task only, never what was said; not in git
$cmd = "`"$relay`" --target $Target --port $Port --log `"$log`""
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$s.TargetPath = $py; $s.Arguments = $cmd; $s.WorkingDirectory = $PSScriptRoot; $s.Save()
Start-Process $py -ArgumentList $cmd -WindowStyle Hidden
Start-Sleep 2
try { "Relay works: http://127.0.0.1:$Port -> $Target, Ollama $((Invoke-RestMethod "http://127.0.0.1:$Port/api/version" -TimeoutSec 10).version)" } catch { "Relay started but $Target did not answer: $($_.Exception.Message)" }
"Starts at sign-in: $(Test-Path $lnk)"
# Opensky's Ollama connection always uses 127.0.0.1; this moves it from the laptop's own Ollama (11434) to the relay.
[Environment]::SetEnvironmentVariable('OPENSKY_OLLAMA_PORT', "$Port", 'User')
Write-Host "Opensky's Ollama connection uses port: $([Environment]::GetEnvironmentVariable('OPENSKY_OLLAMA_PORT','User'))"
