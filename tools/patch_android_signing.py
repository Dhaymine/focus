"""Idempotently configures release signing in android/app/build.gradle.kts.

If android/key.properties exists (written by CI from GitHub secrets) the release
build is signed with that key. Otherwise the debug key is kept, so builds
without secrets still work.
"""
import pathlib
import re
import sys

kts = pathlib.Path("android/app/build.gradle.kts")
if not kts.exists():
    sys.exit("android/app/build.gradle.kts not found")

text = kts.read_text()
if "FOCUS_SIGNING" in text:
    print("Signing already configured")
    sys.exit(0)

# Imports must be the first statements of a Kotlin script.
imports = ["import java.io.FileInputStream", "import java.util.Properties"]
lines = text.split("\n")
existing = {l.strip() for l in lines if l.startswith("import ")}
missing = [i for i in imports if i not in existing]
last_import = -1
for i, line in enumerate(lines):
    if line.startswith("import "):
        last_import = i
lines[last_import + 1:last_import + 1] = missing
text = "\n".join(lines)

header = """
// FOCUS_SIGNING
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}
"""

# Put the header right after the plugins { } block when there is one.
m = re.search(r"plugins\s*\{.*?\n\}\n", text, re.S)
if m:
    text = text[:m.end()] + header + text[m.end():]
else:
    text = header + text

signing_block = """
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
"""
text, n = re.subn(r"(\n\s*android\s*\{)", r"\1" + signing_block, text, count=1)
if n == 0:
    print(text)
    sys.exit("android { block not found in build.gradle.kts")

text, n = re.subn(
    r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
    'signingConfig = if (keystorePropertiesFile.exists()) '
    'signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
    text,
    count=1,
)
if n == 0:
    print("WARNING: debug signingConfig line not found; release stays as is")

kts.write_text(text)
print("--- build.gradle.kts after signing patch ---")
print(text)
