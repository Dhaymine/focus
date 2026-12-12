"""Idempotent branding: app icon (Android, Windows, Linux), app name and developer name.

The icons themselves come from assets/branding/app_logo.png through
tool/generate_app_icons.py; this script only calls it and sets names.
"""
import pathlib
import re
import subprocess
import sys

# The application icon is NOT drawn here any more. The single approved source is
# assets/branding/app_logo.png (black, white open ring and dot); the platform
# icons are generated from it by tool/generate_app_icons.py (Pillow). Older
# versions of this script drew a purple/blue gradient icon over the committed
# ones in every CI run, which is why the installed icon never changed.


def write_icons():
    root = pathlib.Path(__file__).resolve().parent.parent
    script = root / "tool" / "generate_app_icons.py"
    try:
        subprocess.run([sys.executable, str(script)], cwd=root, check=True)
    except Exception as e:  # Pillow missing: the committed icons stay as they are
        print("Icons not regenerated (committed icons kept):", e)


write_icons()

# ------------------------------------------------------------------ Android
manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if manifest.exists():
    text = manifest.read_text()
    new = text.replace('android:label="focus"', 'android:label="FOCUS"')
    if new != text:
        manifest.write_text(new)
        print("Android app name set")

# ------------------------------------------------------------------ Windows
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

print("Branding applied")
