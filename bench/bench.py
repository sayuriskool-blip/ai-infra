"""Latency and accuracy benchmark for an Ollama endpoint. Standard library only.

python bench/bench.py --url http://127.0.0.1:11434 --model TAG [--vision] --label where
Every number is wall-clock time measured by the caller, so network time is included.
"""
import argparse, base64, http.client, json, os, platform, re, statistics as st, time
from urllib.parse import urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
ROUTES = [  # (what the user says, the mode it should be routed to)
    ("What is the difference between DDR5 and DDR4?", "chat"),
    ("Explain recursion like I'm five", "chat"),
    ("What is the fastest open AI computer-control model right now?", "research"),
    ("What's the weather in Los Angeles tomorrow?", "research"),
    ("Look up reviews of the newest noise cancelling headphones", "research"),
    ("Open Spotify and play my focus playlist", "computer"),
    ("Click the blue Apply button", "computer"),
    ("Put these three windows side by side", "computer"),
    ("Install 7-Zip", "direct"),
    ("How much free space is on my C drive?", "direct"),
    ("Rename every photo in this folder by date", "direct"),
    ("Research the best local speech model and install it", "hybrid"),
]
ROUTE_SYS = (
    "Route the request to one mode. chat: answerable from general knowledge. research: needs current or "
    "external information; done in the background, never in the visible browser. computer: needs clicking, "
    "typing or arranging things in a visible app. direct: best done with a terminal command, script or file "
    "operation, including installs and questions about this PC. hybrid: needs research and then an action. "
    'Reply with only this JSON and nothing before it: {"mode":"..."}'
)
ROUTE_SCHEMA = {"type": "object", "properties": {"mode": {"enum": ["chat", "research", "computer", "direct", "hybrid"]}}, "required": ["mode"]}
POINT_SCHEMA = {"type": "object", "properties": {"x": {"type": "integer"}, "y": {"type": "integer"}}, "required": ["x", "y"]}


class Client:
    """One persistent connection, so repeat calls skip the TCP/TLS handshake."""
    def __init__(self, url):
        u = urlparse(url); self.u = u
        cls = http.client.HTTPSConnection if u.scheme == "https" else http.client.HTTPConnection
        self.c = cls(u.hostname, u.port, timeout=600)

    def chat(self, model, messages, schema=None, num_predict=64, think=False):
        body = {"model": model, "messages": messages, "stream": True, "keep_alive": -1,
                "options": {"temperature": 0, "num_predict": num_predict, "num_ctx": 8192}}
        if schema: body["format"] = schema
        if think is not None: body["think"] = think
        t0 = time.perf_counter(); first = None; out = []; last = {}
        self.c.request("POST", "/api/chat", json.dumps(body), {"Content-Type": "application/json"})
        r = self.c.getresponse()
        if r.status != 200:
            raise RuntimeError(f"HTTP {r.status}: {r.read()[:300]!r}")
        for line in r:
            if not line.strip(): continue
            d = json.loads(line)
            if d.get("error"): raise RuntimeError(d["error"])
            m = d.get("message", {})
            if first is None and (m.get("content") or m.get("thinking")): first = time.perf_counter() - t0
            out.append(m.get("content") or "")
            if d.get("done"): last = d
        total = time.perf_counter() - t0
        rate = last.get("eval_count", 0) / (last.get("eval_duration", 0) / 1e9) if last.get("eval_duration") else 0
        return {"text": "".join(out), "ttft": first or total, "total": total, "tps": rate,
                "load": last.get("load_duration", 0) / 1e9, "prompt_tokens": last.get("prompt_eval_count", 0)}

    def rtt(self, n=15):
        xs = []
        for _ in range(n):
            t = time.perf_counter(); self.c.request("GET", "/api/version"); self.c.getresponse().read()
            xs.append((time.perf_counter() - t) * 1000)
        return xs


def ms(xs): return {"median_ms": round(st.median(xs) * 1000), "max_ms": round(max(xs) * 1000)}


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--url", default="http://127.0.0.1:11434"); a.add_argument("--model", required=True)
    a.add_argument("--label", required=True); a.add_argument("--vision", action="store_true")
    a.add_argument("--image", default="settings_1440.jpg"); a.add_argument("--coords", choices=["norm1000", "pixel"], default="norm1000")
    a.add_argument("--think-default", action="store_true", help="do not send the think flag")
    a.add_argument("--out", default=os.path.join(HERE, "..", "results"))
    o = a.parse_args(); think = None if o.think_default else False
    c = Client(o.url); res = {"label": o.label, "model": o.model, "host": platform.system(), "when": time.strftime("%Y-%m-%d %H:%M")}
    res["http_rtt_ms"] = round(st.median(c.rtt()), 1)
    warm = c.chat(o.model, [{"role": "user", "content": "Say ok."}], num_predict=4, think=think)
    res["cold_load_s"] = round(warm["load"], 2)
    hits, rows, miss = 0, [], []
    for q, want in ROUTES:
        r = c.chat(o.model, [{"role": "system", "content": ROUTE_SYS}, {"role": "user", "content": q}], ROUTE_SCHEMA, 24, think)
        try: got = json.loads(r["text"])["mode"]
        except Exception: got = "invalid:" + r["text"][:40]
        hits += got == want; rows.append(r)
        if got != want: miss.append(f"{q} -> {got} (wanted {want})")
    res["routing"] = {"correct": f"{hits}/{len(ROUTES)}", **ms([r["total"] for r in rows]), "misses": miss}
    r = c.chat(o.model, [{"role": "user", "content": "In about 150 words, explain how a heat pump works."}], None, 220, think)
    res["answer"] = {"ttft_ms": round(r["ttft"] * 1000), "tokens_per_s": round(r["tps"], 1)}
    if o.vision:
        truth = json.load(open(os.path.join(HERE, "assets", "settings.json"))); W, H = truth["width"], truth["height"]
        img = base64.b64encode(open(os.path.join(HERE, "assets", o.image), "rb").read()).decode()
        ok, rows, miss = 0, [], []
        unit = "using coordinates normalized to 0-1000 on both axes" if o.coords == "norm1000" else f"in pixels of a {W}x{H} screen"
        for t in truth["targets"]:
            r = c.chat(o.model, [{"role": "user", "content": f"Return the click point for {t['ask']}, {unit}, as JSON with integer x and y.", "images": [img]}], POINT_SCHEMA, 32, think)
            try:
                p = json.loads(r["text"]); x, y = p["x"], p["y"]
                if o.coords == "norm1000": x, y = x * W / 1000, y * H / 1000
                b = t["box"]; good = b[0] <= x <= b[2] and b[1] <= y <= b[3]
            except Exception: good, x, y = False, None, None
            ok += good; rows.append(r)
            if not good: miss.append(f"{t['ask']} -> {x},{y} box {t['box']}")
        n = len(truth["targets"])
        res["grounding"] = {"correct": f"{ok}/{n}", "image": o.image, "image_kb": round(len(img) * 3 / 4096), "prompt_tokens": rows[0]["prompt_tokens"],
                            "first_ms": round(rows[0]["total"] * 1000), **ms([r["total"] for r in rows[1:]]), "misses": miss}
    os.makedirs(o.out, exist_ok=True)
    name = re.sub(r"[^\w.-]+", "_", f"{o.label}__{o.model}{'__' + o.image[:-4] if o.vision else ''}") + ".json"
    json.dump(res, open(os.path.join(o.out, name), "w"), indent=2); print(json.dumps(res, indent=2))


if __name__ == "__main__":
    main()
