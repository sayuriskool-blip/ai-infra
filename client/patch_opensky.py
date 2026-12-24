"""Makes Opensky's bar calmer. Opensky is MIT licensed (github.com/saadkamal/opensky); this changes main.js and bar.js in the installed copy.

1. The bar stays on screen while Opensky takes a picture. Windows leaves it out of the picture instead, as Opensky already does for its pointer.
   If Windows doesn't agree to that, the bar hides as before.
2. The shortcut is a microphone switch, and never takes the keyboard:
   - closed, or showing an old answer: the bar appears and listens
   - listening, and something was said: the microphone goes off, and what was said is still carried out or answered. Before, it was thrown away
   - listening, and nothing was said: it closes
   - already clicking or typing: everything stops at once and it closes. So does a second press while it is still thinking
   After the last request the bar goes away by itself, unless there is something to read.
3. Holding the shortcut counts as one press.
Approvals work as before, except that "yes" can't be spoken once the microphone is off. Clicking the bar still gives it the keyboard, for typing.

python patch_opensky.py ARCHIVE [--check | --undo]     (Opensky must be closed; client/configure-opensky.ps1 does that)
An Opensky update replaces the file, so run configure-opensky.ps1 again after one. If the code has changed, this stops without changing anything.
"""
import json, os, shutil, struct, sys
MARK = "/* ai-infra patch */"
EDITS = {"main.js": [
    ("let visibility;\n", f"""let visibility;
{MARK}
let leftOutOfPictures = () => false;
// The microphone is off, but what was said last is still being carried out.
let lastWords = false,
  goAway;
"""),
    ("    visibility = new Visibility(bar, driver, driver.leaving && barLeaves);\n", """    visibility = new Visibility(bar, driver, driver.leaving && barLeaves);
    if (windows)
      leftOutOfPictures = () => {
        const handle = bar.getNativeWindowHandle();
        if (driver.leftOut(handle)) return true;
        bar.setContentProtection(true);
        return driver.leftOut(handle);
      };
    leftOutOfPictures();
"""),
    ("    if (!reviewing() && visibility.park()) {\n      presence?.setToolTip(", "    if (!reviewing() && !leftOutOfPictures() && visibility.park()) {\n      presence?.setToolTip("),
    ("  if (!voice || !whisperLanguage(config.language)) return false;\n", "  if (!voice || lastWords || !whisperLanguage(config.language)) return false;\n"),
    ("  voice = busy = holding = false;\n", "  voice = busy = holding = lastWords = false;\n  clearTimeout(goAway);\n"),
    ("  guard.reset(numbers.active, { keepWarm: true });\n", """  if (lastWords) {
    lastWords = voice = false;
    clearTimeout(goAway);
    if (!["reply", "notice", "paused"].includes(kind))
      goAway = setTimeout(
        () => {
          if (!voice && !busy && !reviewing() && !bar.isDestroyed() && !bar.isFocused())
            hideBar();
        },
        message ? 3000 : 0,
      );
  }
  guard.reset(numbers.active, { keepWarm: true });
"""),
    ("  if (!voice) return;\n  // While a question is open", "  if (!voice || lastWords) return;\n  // While a question is open"),
    ("        hearing = true;\n", "        hearing = true;\n        acted = false;\n"),      # what the request before did says nothing about this one
    ("""    const toggle = () => {
      if (!bar.isVisible() && setup?.pressed()) return;
      if (bar.isVisible() && bar.isFocused()) {
        stop();
        hideBar();
      } else {
        open();
      }
    };
""", """    const original = () => {
      if (!bar.isVisible() && setup?.pressed()) return;
      if (bar.isVisible() && bar.isFocused()) {
        stop();
        hideBar();
      } else {
        open();
      }
    };
    let last = 0,
      down;
    // Windows repeats a held shortcut. Until the keys are up, it's one press.
    const keysUp = async () => {
      while (driver.heldKeys?.().length && Date.now() - last < 1000)
        await delay(20);
    };
    const microphone = async (up) => {
      clearTimeout(goAway);
      if (!voice && !busy) {
        visibility.cancelFocus();
        visibility.parked = false;
        if (!bar.isFocused()) noteWindow();
        if (!bar.isVisible()) {
          if (manyScreens && workScreen.all().length > 1) await bringBar();
          if (bar.isDestroyed()) return;
          bar.showInactive();
        }
        guard.access.warm?.();
        return ui("listen");
      }
      const speech = live?.speech;
      const speaking = !!speech?.active && !speech.held;
      const acting = executing !== undefined || (busy && acted && !speaking);
      if (!voice || lastWords || acting || !(speaking || busy)) {
        stop();
        return hideBar();
      }
      lastWords = true;
      ui("mute");
      if (!speaking) return;
      // The keys of this press must not look like somebody typing.
      const token = epoch;
      await up;
      if (token === epoch && lastWords && live?.speech === speech && speech.active)
        speech.end();
    };
    const toggle = () => {
      last = Date.now();
      if (down) return;
      down = keysUp().finally(() => (down = undefined));
      if (
        !windows ||
        !config.onboarded ||
        config.voice === false ||
        !configured() ||
        hearsDirectly() ||
        lesson ||
        setup?.active ||
        windowOnly.active ||
        numbers.active ||
        reviewing()
      )
        return original();
      microphone(down).catch((e) => stop(e.message));
    };
"""),
], "bar.js": [
    ("""    case "reset":
      reset();
      break;
""", f"""    case "mute": {MARK}
      // Release the microphone, and leave the request and its picture alone.
      clearTimeout(audioTimer);
      context?.close();
      context = null;
      stream?.getTracks().forEach((t) => t.stop());
      stream = null;
      voice = audioReady = waiting = false;
      if (mode === "listening") show("working", said || tr("Working"));
      refresh();
      break;
    case "reset":
      reset();
      break;
"""),
]}


def edit(name, text):
    for old, new in EDITS[name]:
        if text.count(old) != 1: raise SystemExit(f"This Opensky version is different, so nothing was changed. The place in {name} that no longer matches: " + old.strip().split("\n")[0])
        text = text.replace(old, new)
    return text

def read(path):
    """An asar archive: sizes, a JSON list of files, then the files one after another."""
    with open(path, "rb") as f: raw = f.read()
    size, length = struct.unpack("<I", raw[4:8])[0], struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[16:16 + length]), raw[8 + size:]

def content(head, body, name): n = head["files"]["app"]["files"][name]; return body[int(n["offset"]):][:n["size"]]

def main(path, mode=""):
    kept = path + ".original"
    if mode == "--undo":
        if not os.path.exists(kept): return print("Not patched.")
        os.replace(kept, path); return print("Original restored.")
    head, body = read(path); now = {n: content(head, body, n) for n in EDITS}; patched = MARK.encode() in now["main.js"]
    if patched: head, body = read(kept)      # start again from the original, so a newer version of this patch replaces an older one
    new = {n: edit(n, content(head, body, n).decode()).encode() for n in EDITS}
    if patched and new == now: return print("Already patched.")
    if mode == "--check": return print("This version can be patched.")
    for n, data in new.items():      # the new files go at the end; the rest stays where it is
        node = head["files"]["app"]["files"][n]; node.update(offset=str(len(body)), size=len(data)); node.pop("integrity", None); body += data
    listing = json.dumps(head, separators=(",", ":"), ensure_ascii=False).encode(); pad = -len(listing) % 4; n = len(listing) + pad
    with open(path + ".new", "wb") as f: f.write(struct.pack("<4I", 4, n + 8, n + 4, len(listing)) + listing + b"\0" * pad + body)
    check = read(path + ".new"); assert all(content(*check, n) == data for n, data in new.items())
    if not patched: shutil.copy2(path, kept)
    os.replace(path + ".new", path); print("Patched.")

if __name__ == "__main__": main(*sys.argv[1:])
