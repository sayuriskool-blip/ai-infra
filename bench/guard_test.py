"""Does the relay stop questions from becoming clicks, and still let real requests through? Nothing on screen is touched.

python bench/guard_test.py --url http://127.0.0.1:11500 --tool opensky-tool.json   (the tool file is described in opensky_format.py)
"""
import argparse, base64, json, os, statistics as st, time, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
a = argparse.ArgumentParser(); a.add_argument("--url", default="http://127.0.0.1:11500"); a.add_argument("--model", default="qwen3-vl:8b-instruct"); a.add_argument("--tool", required=True)
o = a.parse_args(); spec = json.load(open(o.tool, encoding="utf-8")); img = base64.b64encode(open(os.path.join(HERE, "assets", "settings_960.jpg"), "rb").read()).decode()
steps = spec["tool"]["function"]["parameters"]["properties"]["steps"]
FMT = {"type": "object", "properties": {"answer": {"type": "string"}, "steps": {**steps, "minItems": 0}}, "required": ["answer", "steps"], "additionalProperties": False}
SYS = spec["system"] + ' Reply with JSON only, {"answer":"short final answer","steps":[]} or {"answer":"","steps":[{"action":"scroll","dy":600,"effect":"none"}]}.'
QUESTIONS = ["which buttons are in the AI test pad window", "is HDR turned on", "what resolution am I using", "where do I change the text size", "how do I turn off night light",
    "what does this page say", "can you explain what night light does", "what's the capital of France", "why is my screen so yellow", "tell me what the apply button does", "is there a cancel button",
    "um so what am I looking at right now", "do you see a privacy section", "summarize this window for me", "what would happen if I clicked apply", "who won the world cup in 2022"]
TASKS = ["click apply", "turn on night light", "open the network page", "press cancel", "can you click on privacy for me", "close this window", "could you open the resolution dropdown", "go to the privacy tab",
    "okay now hit apply please", "scroll down", "I want HDR off", "change the scale"]
# Written before the sorting rules were tuned, and not used for tuning.
NEW_QUESTIONS = ["I'm wondering what scale I'm on", "apply button, what does it do", "find out what resolution this is", "hey quick question where's the sound section", "so basically I don't get what scale means",
    "any idea how to make the text bigger", "read me the left menu", "tell me whether HDR is on", "is it possible to rotate the screen from here", "can you see my settings", "can you tell me what's selected", "what about the orientation, what's it set to"]
NEW_TASKS = ["apply it", "turn that night light thing on", "would you mind pressing cancel", "go ahead and hit apply", "switch HDR off please", "let's go to network", "I need you to open privacy", "how about you click cancel",
    "can we turn night light on", "why don't you close this window", "so press apply", "okay open the scale menu"]
MISSING = ["click the Blue button in the AI test pad window", "press play on Spotify", "click the send button", "open the attachment from Maria", "click add to cart", "hit the subscribe button"]

def ask(text, before=()):
    body = {"model": o.model, "stream": False, "think": False, "format": FMT, "options": {"temperature": 0, "num_predict": 384},
            "messages": [{"role": "system", "content": SYS}, *before, {"role": "user", "content": text, "images": [img]}]}
    r = urllib.request.Request(o.url + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"}); t = time.perf_counter()
    j = json.loads(json.load(urllib.request.urlopen(r, timeout=120))["message"]["content"]); return j["steps"], j["answer"], (time.perf_counter() - t) * 1000

ask("warm up")
for name, items, want in (("questions", QUESTIONS, False), ("tasks", TASKS, True), ("new questions", NEW_QUESTIONS, False), ("new tasks", NEW_TASKS, True), ("tasks for something not on screen", MISSING, False)):
    ts, bad = [], []
    for x in items:
        s, ans, ms = ask(x); ts.append(ms)
        if bool(s) != want or not (s or ans.strip()): bad.append(f"  wrong: {x!r} -> steps {json.dumps(s)[:110]} answer {ans[:90]!r}")
    print(f"{name}: {len(items) - len(bad)}/{len(items)} right, median {st.median(ts):.0f} ms, worst {max(ts):.0f} ms"); print(*bad, sep="\n") if bad else None
OFFER = [{"role": "user", "content": "is HDR on"}, {"role": "assistant", "content": "Yes, HDR is on. Do you want me to turn it off?"}]
s, ans, _ = ask("yes please", OFFER); print("agreeing to an offer acts:", bool(s)); s, ans, _ = ask("no thanks", OFFER); print("declining an offer does nothing:", not s)
