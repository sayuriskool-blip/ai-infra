# GPU server setup for Ollama. Run as the normal user; needs no admin rights and no reboot.
# Does not touch networking, firewall, drivers, WSL, Hyper-V or power settings.
param([string[]]$Models = @('qwen3-vl:4b-instruct','qwen3-vl:8b-instruct','qwen4:35b-a3b'), [switch]$NoPush)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$log = Join-Path $root 'results\server-setup.txt'
function Say($m) { $l = "$(Get-Date -Format HH:mm:ss) $m"; Write-Host $l; Add-Content $log $l -Encoding ascii }
Set-Content $log "server setup $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -Encoding ascii

if (-not $NoPush -and -not (git -C $root config user.email)) {
  $u = gh api user | ConvertFrom-Json
  git -C $root config user.name $u.login; git -C $root config user.email "$($u.id)+$($u.login)@users.noreply.github.com"
}

# --- 1. inventory (hardware only, nothing personal)
$cs = Get-CimInstance Win32_ComputerSystem
Say "cpu: $((Get-CimInstance Win32_Processor).Name.Trim())"
Say "board: $((Get-CimInstance Win32_BaseBoard).Product)"
Say "ram: $([math]::Round($cs.TotalPhysicalMemory/1GB)) GB"
Get-CimInstance Win32_PhysicalMemory | ForEach-Object { Say "  dimm $($_.PartNumber.Trim()) $([math]::Round($_.Capacity/1GB)) GB rated $($_.Speed) running $($_.ConfiguredClockSpeed)" }
Get-PSDrive -PSProvider FileSystem | Where-Object Free | ForEach-Object { Say "disk $($_.Name): $([math]::Round($_.Free/1GB)) GB free" }
Say "gpu: $(nvidia-smi --query-gpu=name,memory.used,memory.total,driver_version --format=csv,noheader)"
Say "autostart ollama: $(Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup\Ollama.lnk")"

# --- 2. Ollama settings (user scope). OLLAMA_HOST is deliberately left at 127.0.0.1.
$want = @{ OLLAMA_KEEP_ALIVE = '-1'; OLLAMA_MAX_LOADED_MODELS = '2'; OLLAMA_NUM_PARALLEL = '1'; OLLAMA_FLASH_ATTENTION = '1'; OLLAMA_CONTEXT_LENGTH = '8192' }
$changed = $false
foreach ($k in $want.Keys) { if ([Environment]::GetEnvironmentVariable($k,'User') -ne $want[$k]) { [Environment]::SetEnvironmentVariable($k,$want[$k],'User'); $changed = $true }; Set-Item "env:$k" $want[$k] }
$exe = "$env:LOCALAPPDATA\Programs\Ollama"
$env:Path = "$exe;$env:Path"
if ($changed) { Say 'settings changed, restarting Ollama'; Get-Process 'ollama app','ollama' -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
if (-not (Get-Process 'ollama app' -ErrorAction SilentlyContinue)) { Start-Process "$exe\ollama app.exe" -WindowStyle Hidden }
$up = $false; foreach ($i in 1..30) { try { $v = (Invoke-RestMethod http://127.0.0.1:11434/api/version -TimeoutSec 2).version; $up = $true; break } catch { Start-Sleep 1 } }
if (-not $up) { Say 'ERROR: Ollama did not start'; exit 1 }
Say "ollama $v is up"
Say "listening on: $((Get-NetTCPConnection -LocalPort 11434 -State Listen | Select-Object -Expand LocalAddress -Unique) -join ', ')"

# --- 3. models, smallest first, each benchmarked as soon as it arrives
$need = @{ 'qwen4:35b-a3b' = 60 }
foreach ($m in $Models) {
  $free = [math]::Round((Get-PSDrive C).Free/1GB); $min = if ($need[$m]) { $need[$m] } else { 25 }
  if ($free -lt $min) { Say "SKIP $m, only $free GB free on C:"; continue }
  $t = Get-Date; Say "pulling $m"; & "$exe\ollama.exe" pull $m
  if ($LASTEXITCODE) { Say "ERROR pulling $m"; continue }
  Say "pulled $m in $([math]::Round(((Get-Date)-$t).TotalMinutes,1)) min"
  foreach ($img in 'settings_1440.jpg','settings_960.jpg') {
    python "$root\bench\bench.py" --model $m --label snowball-local --vision --image $img
    if ($LASTEXITCODE) { Say "ERROR benchmarking $m with $img" } }
  Say "loaded: $((& "$exe\ollama.exe" ps | Select-Object -Skip 1) -join ' | ')"
  Say "vram: $(nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader)"
  if (-not $NoPush) { Push-Location $root; git add results; git commit -qm "Benchmark $m on snowball"; git pull -q --rebase; git push -q; Pop-Location }
}
Say 'done'
if (-not $NoPush) { Push-Location $root; git add results; git commit -qm 'Server setup log'; git pull -q --rebase; git push -q; Pop-Location }
