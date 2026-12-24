# Status

## Rules for the GPU PC (snowball)

Nobody is physically near it, it is on campus Wi-Fi, and Chrome Remote Desktop is the only confirmed way in. So: no reboots, no driver or BIOS changes, no WSL or Hyper-V (they add virtual network adapters), and no VPN or firewall change without a second working way in.

## Decisions

| Decision | Why |
|---|---|
| Native Windows, no Linux VM or WSL | Ollama and llama.cpp both run natively with CUDA; WSL would need a networking change and probably a reboot |
| Ollama first, llama.cpp as the challenger | Fastest route to a baseline; replace it only if a benchmark says so |
| Models from their own publishers first | Community re-uploads only if they measure clearly better |
| Ollama stays on 127.0.0.1 | Other devices reach it through Tailscale, so nothing is open to campus Wi-Fi or the internet |
