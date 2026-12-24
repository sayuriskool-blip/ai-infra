"""Makes screenshots smaller before they go to the GPU PC. Used by relay.py.

Opensky sends pictures 1440 pixels wide. At 960 the 8B model answered sooner and hit no fewer small targets
(results/small-targets-laptop-to-snowball.txt). Clicks are given as 0 to 1000 across the picture, so its size doesn't move them.
Close-ups stay as they are: Opensky asks for one when it needs the detail. Without Pillow, or if a picture can't be read, it goes as it is.
"""
import base64, io
try: from PIL import Image
except ImportError: Image = None

WIDTH = 960


def smaller(picture):
    """A base64 picture, no wider than WIDTH."""
    try:
        im = Image.open(io.BytesIO(base64.b64decode(picture)))
        if im.width <= WIDTH: return picture
        out = io.BytesIO(); im.convert("RGB").resize((WIDTH, round(im.height * WIDTH / im.width)), Image.LANCZOS).save(out, "JPEG", quality=85)
        return base64.b64encode(out.getvalue()).decode()
    except Exception: return picture


def shrink(messages):
    """The same messages with smaller screenshots."""
    if not Image: return messages
    return [{**m, "images": [smaller(p) for p in m["images"]]} if m.get("images") and "Close-up only" not in m.get("content", "") else m for m in messages]
