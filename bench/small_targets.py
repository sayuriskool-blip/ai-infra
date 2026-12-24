"""Do clicks stay accurate on crowded screens when the picture is made smaller? Every request gets a fresh picture, as in real use,
because Ollama reuses its work on a picture it has just seen. Draws bench/assets/busy.html with Edge in the background; nothing is clicked.

python bench/small_targets.py --tool opensky-tool.json [--widths 1440 1200 960] [--each 14]
"""
import argparse, base64, io, json, os, random, re, statistics as st, subprocess, tempfile, time, urllib.request
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
a = argparse.ArgumentParser(); a.add_argument("--url", default="http://127.0.0.1:11500"); a.add_argument("--model", default="qwen3-vl:8b-instruct"); a.add_argument("--tool", required=True)
a.add_argument("--widths", type=int, nargs="+", default=[1440, 1200, 960]); a.add_argument("--each", type=int, default=14); a.add_argument("--draw-only", metavar="FOLDER"); o = a.parse_args()
spec = json.load(open(o.tool, encoding="utf-8")); steps = spec["tool"]["function"]["parameters"]["properties"]["steps"]; rnd = random.Random(7)
FMT = {"type": "object", "properties": {"answer": {"type": "string"}, "steps": {**steps, "minItems": 0}}, "required": ["answer", "steps"], "additionalProperties": False}
HINT = ' Reply with JSON only, {"answer":"short final answer","steps":[]} or {"answer":"","steps":[{"action":"scroll","dy":600,"effect":"none"}]}.'

def draw(kind, folder):
    url = "file:///" + os.path.join(HERE, "assets", "busy.html").replace("\\", "/") + "#" + kind; png = os.path.join(folder, kind + ".png")
    base = [EDGE, "--headless=new", "--disable-gpu", "--no-first-run", "--hide-scrollbars", "--window-size=1440,900", f"--user-data-dir={folder}\\profile"]
    subprocess.run([*base, "--screenshot=" + png, url], capture_output=True, timeout=60)
    dom = subprocess.run([*base, "--dump-dom", url], capture_output=True, timeout=60).stdout.decode("utf-8")
    boxes = json.loads(re.search(r'id="boxes">(.*?)</script>', dom, re.S)[1])
    for b in boxes: b["box"][0] += 30 * b["ask"].startswith("the message from")      # the row's checkbox does something else
    return Image.open(png).convert("RGB"), boxes

def picture(im, width):
    im = im.copy(); im.putpixel((rnd.randrange(im.width), im.height - 1), (rnd.randrange(256),) * 3); im.paste((rnd.randrange(200, 256),) * 3, (1430, 0, 1440, 8))   # never the same picture twice
    first = io.BytesIO(); im.save(first, "JPEG", quality=78)          # what Opensky sends
    if width == im.width: return first.getvalue()
    out = io.BytesIO(); Image.open(first).resize((width, round(im.height * width / im.width)), Image.LANCZOS).save(out, "JPEG", quality=85); return out.getvalue()

with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
    screens = {k: draw(k, tmp) for k in ("mail", "sheet", "code")}
if o.draw_only: [im.save(os.path.join(o.draw_only, k + ".png")) for k, (im, _) in screens.items()]; print({k: len(b) for k, (_, b) in screens.items()}); raise SystemExit
tests = [(k, t) for k, (_, boxes) in screens.items() for t in rnd.sample([b for b in boxes if b["box"][3] <= 900], o.each)]
for width in o.widths:
    hit, ms, miss, low = {}, [], [], []
    for k, t in tests:
        body = {"model": o.model, "stream": False, "think": False, "keep_alive": -1, "format": FMT, "options": {"temperature": 0, "num_predict": 384}, "messages": [
            {"role": "system", "content": spec["system"] + HINT}, {"role": "user", "content": "Click " + t["ask"], "images": [base64.b64encode(picture(screens[k][0], width)).decode()]}]}
        s = time.perf_counter(); d = json.load(urllib.request.urlopen(urllib.request.Request(o.url + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"}), timeout=120)); ms.append((time.perf_counter() - s) * 1000)
        try: c = [x for x in json.loads(d["message"]["content"])["steps"] if "click" in x["action"]][0]; x, y, b = c["x"] * 1.44, c["y"] * .9, t["box"]; good = b[0] - 2 <= x <= b[2] + 2 and b[1] - 2 <= y <= b[3] + 2; low.append(y - (b[1] + b[3]) / 2); got = f"{x:.0f},{y:.0f}"
        except (KeyError, IndexError, ValueError, TypeError): good, got = False, "no click"
        hit[k] = hit.get(k, 0) + good
        if not good: miss.append(f"{k}: {t['ask']} -> {got} box {t['box']}")
    print(json.dumps({"width": width, "right": f"{sum(hit.values())}/{len(tests)}", **hit, "too_low_px": round(st.median(low), 1), "median_ms": round(st.median(ms)), "p90_ms": round(sorted(ms)[int(len(ms) * .9)]), "max_ms": round(max(ms))}), flush=True)
    for m in miss: print("   miss", m)
