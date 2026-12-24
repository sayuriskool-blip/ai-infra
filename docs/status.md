# Status

Last updated 2026-12-23.

## What works now

```
Opensky (laptop) -> relay 127.0.0.1:11500 (laptop) -> Tailscale -> Ollama 127.0.0.1:11434 (snowball, RTX 4090)
```

- snowball serves `qwen3-vl:4b-instruct` and `qwen3-vl:8b-instruct`, both kept loaded (16 of 24.5 GB video memory). Ollama starts at sign-in.
- Ollama is reachable only from the owner's Tailscale devices, never from campus Wi-Fi or the internet.
- The relay starts at sign-in on the laptop. Opensky is connected to it and answers questions about the screen.
- Opensky asks before every click and keystroke. Only a person can press Allow: its approval window can't be read or clicked by automation.

## Known problems

| Problem | Detail | Plan |
|---|---|---|
| Opensky can act on a question | Asked "Which buttons are in the AI test pad window?" while that window was not visible, it pressed something instead of answering. Its default approval setting ("Only when it matters") let that through. With the window visible, it answered correctly and pressed nothing | Approvals are now "every click". Next: decide question or action before Opensky's model can propose steps |
| Connection is relayed | Tailscale goes through its Los Angeles relay because campus Wi-Fi blocks a direct path. About 75-80 ms per request | Recheck when snowball has Ethernet or another network |
| Frequent approval prompts | Side effect of asking before every click | Go back to `-Ask matters` once questions can no longer turn into clicks |
| Voice is off | The microphone permission is the owner's to give | Opensky settings, Voice |

## How to

| Task | Command (from this folder, on the laptop) |
|---|---|
| Check the link | `powershell -ExecutionPolicy Bypass -File client\check-link.ps1` |
| Restart the relay | `powershell -ExecutionPolicy Bypass -File client\install-relay.ps1` |
| Change Opensky's model | `powershell -ExecutionPolicy Bypass -File client\configure-opensky.ps1 -Model qwen3-vl:4b-instruct` |
| Stop using snowball from this laptop | `powershell -ExecutionPolicy Bypass -File client\install-relay.ps1 -Remove` |
| Stop sharing models (run on snowball) | `tailscale serve --tcp=11434 off` |

**Connect another Windows laptop:** sign in to Tailscale with the same account, clone this repo, run `client\install-relay.ps1`, install Opensky and open it once, then run `client\configure-opensky.ps1`.

**Opensky says it can't reach the local server:** run `check-link.ps1`. If snowball doesn't answer, it is off, asleep or signed out of Tailscale; open it through Chrome Remote Desktop. If it does answer, rerun `install-relay.ps1`.

**Set up a new GPU PC:** install Tailscale and Ollama, clone this repo, run `server\setup-server.ps1`, then `server\share-on-tailnet.ps1`.

## Rules for the GPU PC (snowball)

Nobody is physically near it and it is on campus Wi-Fi. Chrome Remote Desktop is the only way to control it. Tailscale is a second network path but gives no remote screen or shell. So: no reboots, no driver or BIOS changes, no WSL or Hyper-V (they add virtual network adapters), and no VPN or firewall change.

## Decisions

| Decision | Why |
|---|---|
| Native Windows, no Linux VM or WSL | Ollama and llama.cpp both run natively with CUDA; WSL would need a networking change and probably a reboot |
| Ollama first, llama.cpp as the challenger | Fastest route to a baseline; replace it only if a benchmark says so |
| Models from their own publishers first | Community re-uploads only if they measure clearly better |
| Ollama stays on 127.0.0.1 | Other devices reach it through Tailscale, so nothing is open to campus Wi-Fi or the internet |
| Opensky's Ollama mode, not "Connect your own server" | Replies are forced into a valid format, and it was faster in both models: 0.52 s against 0.76 s (4B), 0.62 s against 0.94 s (8B). The other mode sometimes got malformed replies. The mode is in Opensky's docs for its command line but not in its setup screen, so an update could change it |
| 8B model in Opensky | 11 of 11 test clicks right against 10 of 11 for 4B, for 0.1 s more. One click apart is a small sample; revisit with real use |
| 960-pixel screenshots in our own tests | 0.36 s for a first look against 0.65 s at 1440 pixels, with no loss of accuracy on the test screen |

## Measured (laptop to snowball, 2026-12-23)

| What | Result |
|---|---|
| Decide what kind of request it is, 4B | 0.12-0.13 s from the laptop, 0.04 s on snowball itself, 0.33 s on the laptop's own small model |
| First word of an answer, 4B | 0.07-0.10 s |
| Find a button on a new 960 px screenshot, 4B | 0.36 s first, 0.39 s median |
| Choose a click in Opensky's format, 8B | 0.62 s median, 0.72 s worst of 11 |

End to end, tested once: "Click the Blue button" typed into Opensky, model on snowball chose it, Opensky asked, Allow was pressed, and `bench\testpad.ps1` logged the click. The time from request to click is not measured yet: the timing script gave unreliable numbers and was removed.

These ran while snowball was downloading a large model, so they may improve. Raw numbers are in `results/`.

## Not done yet

- Large model (Qwen4 35B) for the Deep tier: downloading on snowball
- Routing: question, research or action, before anything can click
- Reliable request-to-click timing
- Voice, and hotkeys for the three tiers
- Comparison with a cloud model and with a Mac
- llama.cpp against Ollama
- Health checks and automatic recovery beyond start at sign-in
- 1Password, T3 Code, iPhone options
- Tailscale signs snowball out when its key expires (180 days by default). Turning that off for snowball is an account setting for the owner
