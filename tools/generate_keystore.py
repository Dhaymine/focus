"""Creates the permanent release keystore for FOCUS (run ONCE, keep the file safe).

Needs the JDK `keytool` (comes with Android Studio / any JDK 17).
    python tools/generate_keystore.py

Prints the four values to store as GitHub secrets. If this key is lost or
replaced, installed copies of the app can no longer be updated in place.
"""
import base64
import pathlib
import secrets
import shutil
import subprocess
import sys

if not shutil.which("keytool"):
    sys.exit("keytool not found. Install a JDK (17) or use the one inside Android Studio.")

out = pathlib.Path("focus-release.jks")
if out.exists():
    sys.exit(f"{out} already exists; refusing to overwrite it.")

alias = "focus"
password = secrets.token_urlsafe(18)  # same password for store and key (PKCS12)
subprocess.run(
    [
        "keytool", "-genkeypair", "-v",
        "-keystore", str(out), "-storetype", "PKCS12",
        "-alias", alias, "-keyalg", "RSA", "-keysize", "2048",
        "-validity", "10000",
        "-storepass", password, "-keypass", password,
        "-dname", "CN=FOCUS, O=Dhaymine, C=MA",
    ],
    check=True,
)

b64 = base64.b64encode(out.read_bytes()).decode()
print("\n=== Add these 4 repository secrets (Settings > Secrets and variables > Actions) ===")
print("ANDROID_KEYSTORE_BASE64   =", b64)
print("ANDROID_KEYSTORE_PASSWORD =", password)
print("ANDROID_KEY_PASSWORD      =", password)
print("ANDROID_KEY_ALIAS         =", alias)
print(f"\nBack up {out} and the password somewhere safe (never commit them).")
