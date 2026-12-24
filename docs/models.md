# What each AI model is for

Checked 2026-12-24. Every model gets a line here when it is added: what it is for, what uses it, who added it, and whether it is safe to delete.

## snowball (4090 PC)

| Model | Size | What it is for | Used by | Added by | Safe to delete? |
|---|---|---|---|---|---|
| `qwen3-vl:4b-instruct` (Ollama) | 3.3 GB | Decides whether a spoken request is a question or a task | Opensky, through the relay | ai-infra setup, 2026-12-23 | Not while Opensky may come back. Fine to unload |
| `qwen3-vl:8b-instruct` (Ollama) | 6.2 GB | Looks at the screen, answers, and picks where to click | Opensky, through the relay | ai-infra setup, 2026-12-23 | Same as above |
| `qwen4:35b-a3b` (Ollama) | 37 GB | Meant for harder requests in Opensky | **Nothing yet** | ai-infra setup, 2026-12-23 | Yes |
| Muse Glimmer 1.5 30B, Q5_K_XL (`Models` folder) | 21.8 GB | General chat and questions, original version | Nothing yet: not added to an app | Owner's request in T3, 2026-12-24 | Owner decides |
| Its `mmproj` file | 2.1 GB | Lets Muse Glimmer read images | Muse Glimmer | Same | Only with Muse Glimmer |
| Its `dflash` file | 1.9 GB | Speeds Muse Glimmer up | Muse Glimmer | Same | Only with Muse Glimmer |
| Muse Glimmer 1.5 30B Uncensored, Q5_K_M (`Models` folder) | 19.8 GB | General chat, version that refuses less | Nothing yet: not added to an app | Owner's request in T3, 2026-12-24 | Owner decides |

Already there before this project. Uses marked * are judged from the folder and file names:

| Model | Size | What it is for | Used by |
|---|---|---|---|
| Cohere Transcribe, Parakeet v2, Parakeet Unified | 1.8 + 0.7 + 0.7 GB | Turning speech into text | Handy* |
| Whisper large-v3, Parakeet v2 int8 | 3.1 + 0.7 GB | Turning speech into text | Vowen* |
| Wan 2.2 image-to-video, high and low | 14.9 + 14.9 GB | Making video from an image | Wan2GP in Pinokio |
| UMT5-XXL, XLM-RoBERTa CLIP | 6.7 + 2.4 GB | Helper files for Wan video* | Wan2GP in Pinokio |
| Qwen3.8 27B Uncensored | 0.9 GB + 0.5 GB unfinished | Unclear. The main download appears to have stopped on 2026-10-15* | Wan2GP folder |

## Laptop

| Model | Size | What it is for | Used by | Added by |
|---|---|---|---|---|
| `fastcrw-extract` (Ollama) | 2.5 GB | Pulling facts out of web pages* | fastCRW web search* | Before this project, 2026-11-24 |
| `qwen3:4b-instruct-2507-q4_K_M` (Ollama) | 2.5 GB | Same date, and probably the base of the one above* | fastCRW* | Before this project, 2026-11-24 |
