"""Writes android/key.properties and the keystore from CI secrets.

A release APK can only be installed as an update over an earlier one when both
are signed with the SAME key. Without a keystore the build would silently use
the Android *debug* key, which GitHub regenerates on every run, so each APK
gets a different signature and Android answers "App not installed".
That is why this step now stops the build instead of falling back, unless
ALLOW_DEBUG_SIGNING=true is set (pull requests only).

Environment: KEYSTORE_B64, KEYSTORE_PASSWORD, KEY_PASSWORD, KEY_ALIAS
"""
import base64
import binascii
import os
import pathlib
import subprocess
import sys

env = os.environ
b64 = env.get("KEYSTORE_B64", "").strip()
store_pw = env.get("KEYSTORE_PASSWORD", "")
key_pw = env.get("KEY_PASSWORD", "")
alias = env.get("KEY_ALIAS", "")

if not (b64 and store_pw and key_pw and alias):
    if env.get("ALLOW_DEBUG_SIGNING") == "true":
        print("::warning::No signing secrets. This APK uses a throwaway debug key "
              "and can NOT be installed over another build.")
        sys.exit(0)
    sys.exit(
        "::error::Android signing secrets are missing (ANDROID_KEYSTORE_BASE64, "
        "ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_PASSWORD, ANDROID_KEY_ALIAS). "
        "Run `python tools/generate_keystore.py` once and add the four values under "
        "Settings > Secrets and variables > Actions. See ANDROID_SIGNING.md."
    )

try:
    data = base64.b64decode(b64, validate=False)
except binascii.Error:
    sys.exit("::error::ANDROID_KEYSTORE_BASE64 is not valid base64")

jks = pathlib.Path("android/app/upload-keystore.jks")
jks.write_bytes(data)
pathlib.Path("android/key.properties").write_text(
    f"storePassword={store_pw}\nkeyPassword={key_pw}\n"
    f"keyAlias={alias}\nstoreFile=upload-keystore.jks\n"
)

# Fail early, with a readable message, when the secrets do not match the file.
r = subprocess.run(
    ["keytool", "-list", "-keystore", str(jks), "-storepass", store_pw,
     "-alias", alias],
    capture_output=True, text=True,
)
if r.returncode != 0:
    sys.exit("::error::The keystore cannot be opened with these secrets "
             "(wrong password, alias or file):\n" + r.stdout + r.stderr)
print("Release signing prepared. Certificate:")
print(r.stdout)
