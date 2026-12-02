# Android signing and installation

## Why "Application non installée" happened

Android only installs an APK over an existing copy if **both are signed with the
same key** (and the version code is not lower). The CI had no keystore secrets, so
it fell back to the Android *debug* key. GitHub creates a brand-new debug key on every
runner, so every build carried a different signature and Android refused to update
the installed app. `versionCode` was also always `1`.

## What changed

- `tools/prepare_android_signing.py`: the build now **fails** when the signing secrets are
  missing (only pull requests may still use the debug key) and checks that the keystore opens.
- `--build-number=${{ github.run_number }}`: the version code grows with every build.
- `tools/verify_apk_signature.sh`: prints the APK certificate; fails if a debug key slipped in.
- `tools/generate_keystore.py`: creates the permanent keystore once.

The application ID (`com.focus.app.focus`) is unchanged.

## One-time setup

1. Back up your data in the app (Sync / backup) if the installed copy has data you want to keep.
2. `python tools/generate_keystore.py` (needs a JDK with `keytool`).
3. Add the four printed values as repository secrets: `ANDROID_KEYSTORE_BASE64`,
   `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.
4. Keep `focus-release.jks` and its password safe, and never commit them. If the key is lost,
   installed copies can no longer be updated in place.

## Build and test

1. Run the **Build** workflow (Actions > Build > Run workflow) or push a `v*` tag for a release.
2. In the "Verify APK signature" step, note the `SHA-256 digest`. It must be identical in every build.
3. Download the `focus-android-apk` artifact, unzip it, copy `app-release.apk` to the phone.
4. **First install only:** uninstall the old FOCUS (it was signed with a different key), then install.
   Android cannot change the signing key of an installed app, so this one-time data loss is unavoidable;
   restore from your backup afterwards.
5. From then on, every new build installs over the previous one and keeps the data.
   To check: `adb install -r app-release.apk`, or just open the APK on the phone.
