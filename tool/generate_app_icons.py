#!/usr/bin/env python3
"""Regenerates the platform launcher icons from the single source logo.

Source: assets/branding/app_logo.png (512x512, black background, white ring
and dot, rounded corners). The same file is shown inside the app (Settings).
Run from the project root:  python3 tool/generate_app_icons.py   (needs Pillow)
"""
from PIL import Image

SRC = "assets/branding/app_logo.png"
logo = Image.open(SRC).convert("RGBA")


def resized(size):
    return logo if size == logo.width else logo.resize((size, size), Image.LANCZOS)


# Android (legacy launcher mipmaps)
for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    resized(size).save(f"android/app/src/main/res/mipmap-{name}/ic_launcher.png", optimize=True)

# Linux (hicolor sizes used by the packaging files and the runtime window icon)
for size in (48, 128, 256, 512):
    resized(size).save(f"linux/packaging/icons/{size}x{size}/focus.png", optimize=True)

# Windows (multi-size .ico)
sizes = [16, 24, 32, 48, 64, 128, 256]
resized(256).save("windows/runner/resources/app_icon.ico", format="ICO",
                  sizes=[(s, s) for s in sizes])
print("Icons regenerated from", SRC)
