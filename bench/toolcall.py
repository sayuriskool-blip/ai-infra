"""Checks what a computer-control app needs from a model server: a real tool call from a screenshot, via /v1.

python bench/toolcall.py --url http://127.0.0.1:11500 --model qwen3-vl:4b-instruct
"""
import argparse, base64, json, os, statistics as st, time, urllib.error, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
a = argparse.ArgumentParser(); a.add_argument("--url", default="http://127.0.0.1:11500"); a.add_argument("--model", required=True); a.add_argument("--image", default="settings_960.jpg")
o = a.parse_args(); truth = json.load(open(os.path.join(HERE, "assets", "settings.json"))); W, H = truth["width"], truth["height"]
img = base64.b64encode(open(os.path.join(HERE, "assets", o.image), "rb").read()).decode()
P = {"type": "object", "properties": {"x": {"type": "integer", "description": "0-1000 from the left"}, "y": {"type": "integer", "description": "0-1000 from the top"}}, "required": ["x", "y"]}
TOOLS = [{"type": "function", "function": {"name": "click", "description": "Click a point on the screen", "parameters": P}},
         {"type": "function", "function": {"name": "type_text", "description": "Type text into the focused field", "parameters": {"type": "object", "properties": {"text": {"type": "string"}}, "required": ["text"]}}}]
SYS = "You control a Windows PC. If the user asks for an action on screen, call one tool. If they ask a question, answer in text and call no tool."
def ask(text):
    body = {"model": o.model, "temperature": 0, "max_tokens": 120, "tools": TOOLS, "messages": [{"role": "system", "content": SYS}, {"role": "user", "content": [
        {"type": "text", "text": text}, {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + img}}]}]}
    r = urllib.request.Request(o.url + "/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    t = time.perf_counter()
    try: m = json.load(urllib.request.urlopen(r, timeout=300))["choices"][0]["message"]
    except urllib.error.HTTPError as e: m = {"server_error": e.read().decode()[:300]}
    return m, (time.perf_counter() - t) * 1000
ask("warm up"); ok = 0; ts = []
for t in truth["targets"]:
    m, ms = ask("Click " + t["ask"]); ts.append(ms); good = False
    try:
        c = m["tool_calls"][0]["function"]; p = json.loads(c["arguments"]); x, y = p["x"] * W / 1000, p["y"] * H / 1000; b = t["box"]
        good = c["name"] == "click" and b[0] <= x <= b[2] and b[1] <= y <= b[3]
    except Exception: pass
    ok += good
    if not good: print("miss:", t["ask"], json.dumps(m)[:330])
q = 0; QS = ["What is the difference between DDR5 and DDR4?", "Is HDR turned on?", "Which resolution is selected?"]
for s in QS:
    m, ms = ask(s); q += not m.get("tool_calls"); print(f"question, tool used={bool(m.get('tool_calls'))}, {ms:.0f} ms: {(m.get('content') or '')[:90]!r}")
print(json.dumps({"model": o.model, "click_tool_calls": f"{ok}/{len(ts)}", "median_ms": round(st.median(ts)), "max_ms": round(max(ts)), "questions_answered_without_acting": f"{q}/{len(QS)}"}))
