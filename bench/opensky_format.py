"""Can a model drive Opensky? Uses Opensky's own action format (MIT, github.com/saadkamal/opensky), exported to a JSON file.

--mode tools: how Opensky talks to "your own server" (/v1, free-form tool call)
--mode schema: how Opensky talks to its Ollama connection (/api/chat, enforced JSON)
"""
import argparse, base64, json, os, statistics as st, time, urllib.error, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
a = argparse.ArgumentParser(); a.add_argument("--url", default="http://127.0.0.1:11500"); a.add_argument("--model", required=True)
a.add_argument("--tool", required=True); a.add_argument("--mode", choices=["tools", "schema"], default="tools"); a.add_argument("--image", default="settings_960.jpg")
o = a.parse_args(); truth = json.load(open(os.path.join(HERE, "assets", "settings.json"))); W, H = truth["width"], truth["height"]
spec = json.load(open(o.tool, encoding="utf-8")); img = base64.b64encode(open(os.path.join(HERE, "assets", o.image), "rb").read()).decode()
steps = spec["tool"]["function"]["parameters"]["properties"]["steps"]
FMT = {"type": "object", "properties": {"answer": {"type": "string"}, "steps": {**steps, "minItems": 0}}, "required": ["answer", "steps"], "additionalProperties": False}
HINT = ' Reply with JSON only, {"answer":"short final answer","steps":[]} or {"answer":"","steps":[{"action":"scroll","dy":600,"effect":"none"}]}.'

def post(path, body):
    r = urllib.request.Request(o.url + path, json.dumps(body).encode(), {"Content-Type": "application/json"}); t = time.perf_counter()
    try: d = json.load(urllib.request.urlopen(r, timeout=300))
    except urllib.error.HTTPError as e: d = {"server_error": e.read().decode()[:200]}
    return d, (time.perf_counter() - t) * 1000

def ask(text):
    """Returns (steps or None, answer, ms, raw)."""
    if o.mode == "tools":
        d, ms = post("/v1/chat/completions", {"model": o.model, "tools": [spec["tool"]], "messages": [{"role": "system", "content": spec["system"]},
            {"role": "user", "content": [{"type": "text", "text": text}, {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + img}}]}]})
        if "server_error" in d: return None, "", ms, d
        m = d["choices"][0]["message"]; c = m.get("tool_calls")
        try: return (json.loads(c[0]["function"]["arguments"]).get("steps") if c else []), m.get("content") or "", ms, m
        except Exception: return None, "", ms, m
    d, ms = post("/api/chat", {"model": o.model, "stream": False, "think": False, "keep_alive": -1, "format": FMT, "options": {"temperature": 0, "num_predict": 384},
        "messages": [{"role": "system", "content": spec["system"] + HINT}, {"role": "user", "content": text, "images": [img]}]})
    try: j = json.loads(d["message"]["content"]); return j["steps"], j["answer"], ms, j
    except Exception: return None, "", ms, d

ask("warm up"); ok = 0; ts = []; miss = []
for t in truth["targets"]:
    s, _, ms, raw = ask("Click " + t["ask"]); ts.append(ms); good = False
    try:
        c = [x for x in s if "click" in x["action"]]; x, y, b = c[0]["x"] * W / 1000, c[0]["y"] * H / 1000, t["box"]
        good = len(c) == 1 and b[0] <= x <= b[2] and b[1] <= y <= b[3]
    except Exception: pass
    ok += good
    if not good: miss.append(t["ask"] + " -> " + json.dumps(raw)[:210])
q = 0; qt = []
for s_ in ["What is the difference between DDR5 and DDR4?", "Is HDR turned on?", "Which resolution is selected?", "Explain what Night light does"]:
    s, ans, ms, raw = ask(s_); qt.append(ms); good = s == [] and bool(ans.strip()); q += good
    if not good: miss.append(s_ + " -> " + json.dumps(raw)[:210])
for m in miss[:6]: print("  miss:", m)
print(json.dumps({"model": o.model, "mode": o.mode, "valid_correct_clicks": f"{ok}/{len(ts)}", "click_median_ms": round(st.median(ts)), "click_max_ms": round(max(ts)), "questions_answered_without_acting": f"{q}/4", "answer_median_ms": round(st.median(qt))}))
