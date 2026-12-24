# T3 Code

## All computers together (2026-12-24)

| | Laptop | Mac | snowball |
|---|---|---|---|
| New threads | Full access | Full access | Full access |
| Agents may use browser and simulators | Yes | Yes | Yes |
| T3 Connect | On | On | **Off, needs the owner's T3 sign-in** |
| Claude signed in | Yes | Yes | **No** |
| Tailscale | Yes | Installed, **not signed in** | Yes |
| Chrome Remote Desktop | Installed, **needs a PIN** | Downloaded, **not installed** | Working |

Links let agents on one computer work on another. All have full access and end after 30 days without use.

| Link | State |
|---|---|
| Laptop to Mac, Mac to laptop | Tested: an agent ran a command on the other computer and got the answer back |
| Laptop to snowball, snowball to laptop | Linked over Tailscale and reachable. No agent has run on snowball, because Claude is not signed in there |
| Mac to snowball, snowball to Mac | Not linked. Needs T3 Connect on snowball or Tailscale on the Mac |

- **iPhone simulator:** tested from the laptop. An agent opened the iPhone 18 Pro Max on the Mac, tapped in Settings and took a screenshot. By hand: open a Mac thread, then right panel > Device.
- **The Mac must be awake with T3 Code open.** It never sleeps on power, but does on battery after 1 minute. The laptop sleeps after 2 hours.
- **No desktop control:** T3 Code controls browsers and phone simulators, not other desktop apps. Chrome Remote Desktop covers those by hand.
- **Link two PCs over Tailscale:** `server/link-t3.ps1`. T3 refuses numeric Tailscale addresses, so it uses the full `.ts.net` name.


Set up on the laptop on 2026-12-23. T3 Code is a control panel for coding agents: it starts Claude Code, Codex and others and shows their work in one window. It is not a model and is separate from Opensky, which controls the screen.

## What is set up

| Item | State |
|---|---|
| Version | 0.1.17, from winget (`T3Tools.T3Code`). The winget fingerprint matched the official GitHub release, and the app is signed by T3 Tools Inc |
| Claude | Works through the Claude Code already on the laptop, using the owner's Claude subscription. No API key |
| Codex | Not installed, so not available |
| Projects | `ai-infra`, `spaces-mail`, `RRStudio`, `RRStudioC`, `Nokkomo` |
| Reachable from | T3 Connect and Network access, both turned on by the owner on 2026-12-24. Pairing or the owner's T3 account is required |

**Tested:** one read-only request through Claude Haiku 5.5 read a file and answered correctly in 11.4 s, with no files changed. Editing, git and voice in T3 Code are not tested.

## Things to know

- **It does not ask before acting.** New threads default to **Full access**: commands and edits run without approval. **Auto** approves routine actions and asks about risky ones. Change it in Settings > Threads > New threads > Permissions.
- **It sends usage data by default** (Minimal: model names, token counts and timings with hashed IDs, no prompts or files). Turn it off in Settings > General > Privacy & telemetry.
- **It can't use the models on snowball for coding.** Its docs say it does not support local models. A local Ollama server can only do small text jobs such as thread titles.
- **Sign-in:** Claude Code needs its own sign-in on each computer (`claude auth login`). The Claude desktop app's sign-in does not carry over.

## Commands

| Task | Command |
|---|---|
| Update | `winget upgrade --id T3Tools.T3Code -e` |
| Remove | `winget uninstall --id T3Tools.T3Code -e` |
| Sign Claude in again | `claude auth login` |
| Quick check | `& "$env:USERPROFILE\.t3\bin\t3.cmd" thread start --provider claudeAgent --model claude-haiku-5-5 --wait . "Reply with OK"` |

## On snowball (the 4090 PC)

`server/setup-t3code.ps1` installed T3 Code 0.1.17 there as a background task that starts at sign-in. The laptop is paired with it, so its threads show up in the laptop's T3 Code window.

- **Private:** it listens only on 127.0.0.1 and is shared with `tailscale serve` on port 3773, like Ollama. No firewall change. Requests from a device that isn't paired are refused (401, checked from the laptop).
- **What a paired device can do:** everything the Windows user can, including commands and files. Remove one with `t3 auth session list` and `t3 auth session revoke <id>` on snowball.
- **Permissions:** new threads there default to **Full access** since 2026-12-24, at the owner's request. The rules file still applies: `~/.claude/CLAUDE.md` on snowball forbids reboots and network, firewall, driver and WSL changes. An agent that broke the connection could not be undone from here.
- **Claude Code there needs its own sign-in** (`claude auth login` on snowball).

| Task | Command (on snowball, in the repo folder) |
|---|---|
| Set up again or repair | `powershell -ExecutionPolicy Bypass -File server\setup-t3code.ps1` |
| Pair another device | the same with `-Pair <tailscale device name>`. The link arrives in that device's Downloads folder, works once and lasts 15 minutes. Open its `pairUrl` in T3 Code: Settings > Environments > Add environment |
| Undo | `tailscale serve --tcp=3773 off`, then `t3 service uninstall` and `t3 uninstall` |

Source: the docs in https://github.com/pingdotgg/t3code, read 2026-12-23.
