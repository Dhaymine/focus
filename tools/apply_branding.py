"""Idempotent branding: app icon (Android, Windows, Linux), app name and developer name.

The icon is drawn here with plain Python (no extra packages) and written into
the generated platform folders during CI.
"""
import math
import pathlib
import re
import struct
import zlib

C0 = (0x7C, 0x5C, 0xFF)
C1 = (0x3D, 0x8B, 0xFF)


def clamp(v):
    return 0.0 if v < 0 else 1.0 if v > 1 else v


def render(size):
    out = bytearray(size * size * 4)
    hs = size / 2
    corner = 0.22 * size
    ring_r = 0.29 * size
    half_t = 0.045 * size
    dot_r = 0.085 * size
    gap0, gap1 = 0.35, 1.25  # radians, clockwise from the top
    two_pi = 2 * math.pi
    i = 0
    for y in range(size):
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            qx = abs(px - hs) - (hs - corner)
            qy = abs(py - hs) - (hs - corner)
            sd = math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - corner
            a_bg = clamp(0.5 - sd)

            t = (px + py) / (2 * size)
            r = C0[0] + (C1[0] - C0[0]) * t
            g = C0[1] + (C1[1] - C0[1]) * t
            b = C0[2] + (C1[2] - C0[2]) * t

            dx = px - hs
            dy = py - hs
            dist = math.hypot(dx, dy)
            ring = clamp(0.5 - (abs(dist - ring_r) - half_t))
            ang = math.atan2(dx, -dy) % two_pi
            inside = min(ang - gap0, gap1 - ang)
            ring *= 1.0 - clamp(0.5 + inside * dist)
            dot = clamp(0.5 - (dist - dot_r))
            fg = max(ring, dot)

            out[i] = int(r + (255 - r) * fg)
            out[i + 1] = int(g + (255 - g) * fg)
            out[i + 2] = int(b + (255 - b) * fg)
            out[i + 3] = int(a_bg * 255)
            i += 4
    return bytes(out)


def png(size):
    rgba = render(size)
    raw = b"".join(
        b"\x00" + rgba[y * size * 4:(y + 1) * size * 4] for y in range(size)
    )

    def chunk(kind, data):
        body = kind + data
        return (
            struct.pack(">I", len(data))
            + body
            + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)
        )

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def ico(sizes):
    images = [(s, png(s)) for s in sizes]
    head = struct.pack("<HHH", 0, 1, len(images))
    offset = 6 + 16 * len(images)
    entries = b""
    blobs = b""
    for s, data in images:
        entries += struct.pack(
            "<BBBBHHII", 0 if s >= 256 else s, 0 if s >= 256 else s,
            0, 0, 1, 32, len(data), offset,
        )
        blobs += data
        offset += len(data)
    return head + entries + blobs


# ------------------------------------------------------------------ Android
res = pathlib.Path("android/app/src/main/res")
if res.exists():
    for folder, size in [
        ("mipmap-mdpi", 48),
        ("mipmap-hdpi", 72),
        ("mipmap-xhdpi", 96),
        ("mipmap-xxhdpi", 144),
        ("mipmap-xxxhdpi", 192),
    ]:
        d = res / folder
        d.mkdir(parents=True, exist_ok=True)
        (d / "ic_launcher.png").write_bytes(png(size))
    # An adaptive icon from the template would hide the PNG files above.
    for any_dpi in res.glob("mipmap-anydpi*"):
        for f in list(any_dpi.glob("ic_launcher*.xml")):
            f.unlink()
    print("Android icon written")

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if manifest.exists():
    text = manifest.read_text()
    new = text.replace('android:label="focus"', 'android:label="FOCUS"')
    if new != text:
        manifest.write_text(new)
        print("Android app name set")

# ------------------------------------------------------------------ Windows
icon_path = pathlib.Path("windows/runner/resources/app_icon.ico")
if icon_path.parent.exists():
    icon_path.write_bytes(ico([16, 24, 32, 48, 64, 128, 256]))
    print("Windows icon written")

main_cc = pathlib.Path("windows/runner/main.cc")
if main_cc.exists():
    try:
        text = main_cc.read_text(encoding="utf-8")
        new = text.replace('L"focus"', 'L"FOCUS"')
        if new != text:
            main_cc.write_text(new, encoding="utf-8")
            print("Windows window title set")
    except Exception as e:
        print("main.cc not changed:", e)

rc = pathlib.Path("windows/runner/Runner.rc")
if rc.exists():
    try:
        text = rc.read_text(encoding="utf-8")
        new = re.sub(r'(VALUE "CompanyName", )"[^"]*"', r'\1"Dhaymine"', text)
        new = re.sub(r'(VALUE "FileDescription", )"[^"]*"', r'\1"FOCUS"', new)
        new = re.sub(r'(VALUE "ProductName", )"[^"]*"', r'\1"FOCUS"', new)
        new = re.sub(
            r'(VALUE "LegalCopyright", )"[^"]*"',
            r'\1"Copyright (C) 2026 Dhaymine. All rights reserved."',
            new,
        )
        if new != text:
            rc.write_text(new, encoding="utf-8")
            print("Windows file properties set")
    except Exception as e:
        print("Runner.rc not changed:", e)

# -------------------------------------------------------------------- Linux
linux_icons = pathlib.Path("linux/packaging")
if linux_icons.exists():
    for size in (48, 128, 256, 512):
        d = linux_icons / "icons" / f"{size}x{size}"
        d.mkdir(parents=True, exist_ok=True)
        (d / "focus.png").write_bytes(png(size))
    print("Linux icons written")

print("Branding applied")
