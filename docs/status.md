# Status

Last updated 2026-12-23.

## What works now

```
Opensky (laptop) -> relay 127.0.0.1:11500 (laptop) -> Tailscale -> Ollama 127.0.0.1:11434 (snowball, RTX 4090)
```

- snowball serves `qwen3-vl:4b-instruct` and `qwen3-vl:8b-instruct`, both kept loaded (16 of 24.5 GB video memory). Ollama starts at sign-in.
- Ollama is reachable only from the owner's Tailscale devices, never from campus Wi-Fi or the internet.
- The relay starts at sign-in on the laptop. Opensky is connected to it and answers questions about the screen.
- Voice is on. Ctrl+Space opens Opensky already listening; speech becomes text on the laptop, never on a server. Speech is set to English, which is faster than Automatic (0.45 s against 0.79 s for the same phrases).
- Opensky's bar is patched on this laptop (`client/patch_opensky.py`, see below).
- The relay sorts every request first. A question can only get a text answer: any click is removed in the relay, whatever the model says. If sorting fails, it counts as a question.
- Opensky asks only before steps that could pay, send, share, delete, move, install or run a command. Only a person can press Allow: its approval window can't be read or clicked by automation.
- T3 Code 0.1.17 runs on the laptop and on snowball, reachable only from the owner's Tailscale devices. On the laptop it runs Claude Code through the owner's Claude subscription. See [t3-code.md](t3-code.md).

## The patched bar

Opensky's bar blinked and was awkward to open and close. `client/configure-opensky.ps1` changes one file of the installed app:

| Before | Now |
|---|---|
| The bar hid for every screenshot (0.31 s for one question) | It stays; Windows leaves it out of the picture. A 15 ms blink remained in 3 of 8 runs |
| Ctrl+Space took the keyboard, and often needed a second press to listen | One press shows the bar and listens. The cursor stays in the app you were using |
| Pressing it right after speaking threw the words away | The microphone goes off and the request is still carried out. If nothing was said, the bar closes. While it clicks or types, a press stops everything |
| Holding Ctrl+Space opened and closed it over and over (13 times in 1.3 s) | One press, however long |

- The bar no longer shows up in screenshots, recordings, screen sharing or remote control of this laptop.
- An Opensky update removes the patch and the blinking comes back. Run `configure-opensky.ps1` again. If the new version's code differs, the patch changes nothing and says so.
- After the last request the bar closes by itself after 3 s, unless there is an answer to read.
- Approvals work as before, except that "yes" can't be spoken once the microphone is off. `-NoPatch` restores the original file.
- Checked in the real app: window, microphone and cursor (`results/opensky-bar.txt`). Sending what was said on the second press is only tested with stand-ins so far.
- Opensky's own tests give the same result with and without the patch (1,543 pass, 6 skipped).

## Known problems

| Problem | Detail | Plan |
|---|---|---|
| It acts on what it hears | While Opensky is listening, nearby speech or a video counts as a request | Press Stop, or say "stop listening", when not using it |
| A question may get lost right after Opensky starts | Seen once in eight runs, in the first start after patching. Cause unknown | Ask again. Look closer if it comes back |
| Small targets on busy screens are often missed | 8B hit 29 of 42 at 960 pixels and 25 of 42 at 1440; spreadsheet cells were worst (`bench/small_targets.py`) | Try a second, zoomed-in look before the click, or another model |
| Connection is relayed | Tailscale goes through its Los Angeles relay because campus Wi-Fi blocks a direct path. About 75-80 ms per request | Recheck when snowball has Ethernet or another network |
| The large model pushes out the fast ones | Qwen4 35B takes 22 of 24.5 GB, so loading it unloads both fast models, and reloading takes seconds to over a minute | Unloaded for now. Decide how the Deep tier gets its turn before using it |

## How to

| Task | Command (from this folder, on the laptop) |
|---|---|
| Check the link | `powershell -ExecutionPolicy Bypass -File client\check-link.ps1` |
| Restart the relay | `powershell -ExecutionPolicy Bypass -File client\install-relay.ps1` |
| Change Opensky's model | `powershell -ExecutionPolicy Bypass -File client\configure-opensky.ps1 -Model qwen3-vl:4b-instruct` |
| Ask before every click | `powershell -ExecutionPolicy Bypass -File client\configure-opensky.ps1 -Ask all` |
| Turn voice off | `powershell -ExecutionPolicy Bypass -File client\configure-opensky.ps1 -NoVoice` |
| Put back Opensky's original bar | `powershell -ExecutionPolicy Bypass -File client\configure-opensky.ps1 -NoPatch` |
| Test the bar (it opens, closes and listens briefly) | `powershell -ExecutionPolicy Bypass -File bench\bar_test.ps1` |
| Unload the large model | `curl.exe http://127.0.0.1:11500/api/generate -d '{\"model\":\"qwen4:35b-a3b\",\"keep_alive\":0}'` |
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
| Question from the relay to a full answer, 8B | 0.24-0.30 s median, 0.53 s worst |
| Request to a chosen action, including sorting, 8B | 0.38-0.41 s median, 0.47 s worst |
| Speech to text on the laptop, five computer-spoken phrases | 0.69-0.71 s, all words right. Real speech not measured |

**The guard** (`bench\guard_test.py`, spoken-style requests against a fake settings screen, nothing clicked):

| | Without | With |
|---|---|---|
| Questions that would have acted | 10 of 28 | 0 of 28 |
| Requests carried out | 24 of 24 | 24 of 24 |
| Requests for something not on screen that acted anyway | 5 of 6, four of them wrong clicks | 1 of 6 (opened Spotify when asked to play it) |

**Large model, Qwen4 35B:** about 100-112 tokens a second on snowball. Its other numbers are not reliable: another test was competing for the graphics card. Rerun it alone.

End to end, tested once: "Click the Blue button" typed into Opensky, model on snowball chose it, Opensky asked, Allow was pressed, and `bench\testpad.ps1` logged the click. The time from request to click is not measured yet: the timing script gave unreliable numbers and was removed.

The first two rows ran while snowball was downloading a large model, so they may improve. Raw numbers are in `results/`.

## Not done yet

- Deep tier: rerun Qwen4 35B alone, then decide when it is loaded
- Research routing: a question that needs the web is still answered from the model's memory or the screen. An unfinished version is on the branch `web-research-wip`; its first answers were right in 9 of 17 checks
- Reliable request-to-click timing
- Hotkeys for the three tiers, streaming speech, spoken replies
- Asked for: ChatGPT-style voice for questions. OpenAI's live voice model needs an API key, costs per use, and would need to be added for questions only
- Comparison with a cloud model and with a Mac
- llama.cpp against Ollama
- Health checks and automatic recovery beyond start at sign-in
- T3 Code on snowball: Claude is not signed in there yet, so no agent has run on it (see [t3-code.md](t3-code.md))
- 1Password, iPhone options
- Tailscale signs snowball out when its key expires (180 days by default). Turning that off for snowball is an account setting for the owner
