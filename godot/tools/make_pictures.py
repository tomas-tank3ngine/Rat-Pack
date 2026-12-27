"""Shrinks the team's 2D art and makes the app icon. Needs: pip install pillow. Run: python tools/make_pictures.py"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.join(HERE, "..", "..", "Assets", "2D", "UI")
ART = os.path.join(HERE, "..", "art")
BACK = (232, 74, 52)


def shrunk(name, wide):
    p = Image.open(os.path.join(UI, name)).convert("RGBA")
    return p.resize((wide, round(p.height * wide / p.width)), Image.LANCZOS)


def on(size, picture, back=None):
    base = Image.new("RGBA", (size, size), back or (0, 0, 0, 0))
    base.alpha_composite(picture, ((size - picture.width) // 2, (size - picture.height) // 2))
    return base


if __name__ == "__main__":
    shrunk("Logo.png", 900).save(os.path.join(ART, "logo.webp"), quality=92)
    counter = "Asset 21.png"
    shrunk(counter, 1000).save(os.path.join(ART, "counter.webp"), quality=90)
    # An adaptive icon can be cropped to its middle two thirds, so the picture stays inside that.
    on(432, shrunk(counter, 285)).save(os.path.join(ART, "icon_front_432.png"))
    Image.new("RGBA", (432, 432), BACK).save(os.path.join(ART, "icon_back_432.png"))
    on(512, shrunk(counter, 440), BACK).save(os.path.join(ART, "icon_512.png"))
    on(192, shrunk(counter, 165), BACK).save(os.path.join(ART, "icon_192.png"))
    on(432, shrunk("Logo.png", 420)).save(os.path.join(ART, "splash.png"))
