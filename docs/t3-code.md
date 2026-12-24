# T3 Code

Set up on the laptop on 2026-12-23. T3 Code is a control panel for coding agents: it starts Claude Code, Codex and others and shows their work in one window. It is not a model and is separate from Opensky, which controls the screen.

## What is set up

| Item | State |
|---|---|
| Version | 0.1.17, from winget (`T3Tools.T3Code`). The winget fingerprint matched the official GitHub release, and the app is signed by T3 Tools Inc |
| Claude | Works through the Claude Code already on the laptop, using the owner's Claude subscription. No API key |
| Codex | Not installed, so not available |
| Project added | `ai-infra` |
| Reachable from | This laptop only (127.0.0.1:3773). T3 Connect, network access and the background service are off |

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

## Next: run agents on snowball

Not done. T3 Code can run as a background service on snowball and be controlled from the laptop or a phone.

- Keep it on 127.0.0.1 there (`T3CODE_HOST=127.0.0.1` in `service.env`) and share it with `tailscale serve`, as Ollama is. The normal setup may ask for a Windows Firewall change, which is not allowed on snowball.
- Claude Code on snowball needs its own sign-in first.
- T3 Connect is the easier option, but it needs a T3 account and a tunnel through Cloudflare.

Source: the docs in https://github.com/pingdotgg/t3code, read 2026-12-23.
