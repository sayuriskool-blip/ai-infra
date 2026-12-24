"""Makes Opensky's bar calmer. Opensky is MIT licensed (github.com/saadkamal/opensky); this changes three places in the installed copy.

1. The bar stays on screen while Opensky takes a picture. Windows leaves it out of the picture instead, as Opensky already does for its pointer.
   If Windows doesn't agree to that, the bar hides as before.
2. The shortcut starts, and pressed again stops and closes, wherever the keyboard is. Before, it closed only if the bar had the keyboard.
   While Opensky waits for approval nothing changes: approvals are not touched.
3. Holding the shortcut counts as one press. Windows repeats a held key, which opened and closed the bar.

python patch_opensky.py ARCHIVE [--check | --undo]     (Opensky must be closed; client/configure-opensky.ps1 does that)
An Opensky update replaces the file, so run configure-opensky.ps1 again after one. If the code has changed, this stops without changing anything.
"""
import json, os, shutil, struct, sys
MARK = "/* ai-infra patch */"
EDITS = [
    ("let visibility;\n", f"let visibility;\nlet leftOutOfPictures = () => false; {MARK}\n"),
    ("    visibility = new Visibility(bar, driver, driver.leaving && barLeaves);\n",
     "    visibility = new Visibility(bar, driver, driver.leaving && barLeaves);\n"
     "    if (windows)\n      leftOutOfPictures = () => {\n        const handle = bar.getNativeWindowHandle();\n        if (driver.leftOut(handle)) return true;\n"
     "        bar.setContentProtection(true);\n        return driver.leftOut(handle);\n      };\n    leftOutOfPictures();\n"),
    ("    if (!reviewing() && visibility.park()) {\n      presence?.setToolTip(", "    if (!reviewing() && !leftOutOfPictures() && visibility.park()) {\n      presence?.setToolTip("),
    ("    const toggle = () => {\n      if (!bar.isVisible() && setup?.pressed()) return;\n      if (bar.isVisible() && bar.isFocused()) {\n        stop();\n        hideBar();\n      } else {\n",
     "    let pressed = 0;\n    const toggle = () => {\n      const now = Date.now(),\n        held = now - pressed < 600;\n      pressed = now;\n      if (held) return;\n"
     "      if (!bar.isVisible() && setup?.pressed()) return;\n      const active = (voice || busy) && !reviewing() && !setup?.active;\n"
     "      if (active || (bar.isVisible() && bar.isFocused())) {\n        stop();\n        hideBar();\n"
     "      } else if (bar.isVisible() && config.voice !== false && !reviewing() && !setup?.active) {\n        choose(\"listen\");\n      } else {\n"),
]

def edit(text):
    for old, new in EDITS:
        if text.count(old) != 1: raise SystemExit("This Opensky version is different, so nothing was changed. The place that no longer matches: " + old.strip().split("\n")[0])
        text = text.replace(old, new)
    return text

def read(path):
    """An asar archive: sizes, a JSON list of files, then the files one after another."""
    with open(path, "rb") as f: raw = f.read()
    size, length = struct.unpack("<I", raw[4:8])[0], struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[16:16 + length]), raw[8 + size:]

def main(path, mode=""):
    kept = path + ".original"
    if mode == "--undo":
        if not os.path.exists(kept): return print("Not patched.")
        os.replace(kept, path); return print("Original restored.")
    head, body = read(path); node = head["files"]["app"]["files"]["main.js"]; start = int(node["offset"]); text = body[start:start + node["size"]].decode()
    if MARK in text: return print("Already patched.")
    new = edit(text).encode()
    if mode == "--check": return print("This version can be patched.")
    node.update(offset=str(len(body)), size=len(new)); node.pop("integrity", None)      # the new file goes at the end; the rest stays where it is
    listing = json.dumps(head, separators=(",", ":"), ensure_ascii=False).encode(); pad = -len(listing) % 4; n = len(listing) + pad
    shutil.copy2(path, kept)
    with open(path + ".new", "wb") as f: f.write(struct.pack("<4I", 4, n + 8, n + 4, len(listing)) + listing + b"\0" * pad + body + new)
    check, rest = read(path + ".new"); m = check["files"]["app"]["files"]["main.js"]; assert rest[int(m["offset"]):][:m["size"]] == new
    os.replace(path + ".new", path); print("Patched.")

if __name__ == "__main__": main(*sys.argv[1:])
