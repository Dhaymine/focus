#!/usr/bin/env python3
"""Regenerates every platform launcher icon from the single source logo.

Source: assets/branding/app_logo.png (512x512, black background, white open
ring and central dot, rounded corners). The same file is shown inside the app
(Settings, AppLogo.asset). tools/apply_branding.py calls this script in CI.
Run from the project root:  python3 tool/generate_app_icons.py   (needs Pillow)
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
SRC = "assets/branding/app_logo.png"
logo = Image.open(SRC).convert("RGBA")


def resized(size):
    return logo if size == logo.width else logo.resize((size, size), Image.LANCZOS)


DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

# Android legacy launcher mipmaps (API < 26)
for name, size in DENSITIES.items():
    resized(size).save(f"android/app/src/main/res/mipmap-{name}/ic_launcher.png", optimize=True)

# Android adaptive icon (API 26+): black background + the logo as foreground.
# The foreground canvas is 108 dp; the logo fills the 72 dp safe zone.
for name, size in DENSITIES.items():
    canvas = size * 108 // 48
    inner = size * 72 // 48 * 1  # 72 dp in px of this density
    fg = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    fg.alpha_composite(resized(inner), ((canvas - inner) // 2, (canvas - inner) // 2))
    fg.save(f"android/app/src/main/res/mipmap-{name}/ic_launcher_foreground.png", optimize=True)

os.makedirs("android/app/src/main/res/mipmap-anydpi-v26", exist_ok=True)
with open("android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml", "w") as f:
    f.write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n'
    )
with open("android/app/src/main/res/values/ic_launcher_background.xml", "w") as f:
    f.write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n'
        '    <color name="ic_launcher_background">#000000</color>\n'
        '</resources>\n'
    )

# Linux (hicolor sizes used by the packaging files and the runtime window icon)
for size in (48, 128, 256, 512):
    resized(size).save(f"linux/packaging/icons/{size}x{size}/focus.png", optimize=True)

# Windows (multi-size .ico: executable, taskbar, window title bar, installer)
sizes = [16, 24, 32, 48, 64, 128, 256]
resized(256).save("windows/runner/resources/app_icon.ico", format="ICO",
                  sizes=[(s, s) for s in sizes])
print("Icons regenerated from", SRC)
