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

header = """// FOCUS_SIGNING
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    java.io.FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

"""

# Statements must come after any import lines.
lines = text.split("\n")
last_import = -1
for i, line in enumerate(lines):
    if line.startswith("import "):
        last_import = i
head = "\n".join(lines[: last_import + 1])
tail = "\n".join(lines[last_import + 1:])
text = (head + "\n" if head else "") + header + tail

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
