import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Small wrapper around the platform secure storage.
/// Never throws: a missing plugin or keystore problem just reports failure.
///
/// Linux: values go to the desktop keyring (Secret Service: GNOME Keyring,
/// KWallet, ...). Minimal desktops have none running, so when the keyring
/// cannot be used the value is kept in a file only the current user can read
/// (mode 600) inside the app data folder. Other platforms are unchanged.
class SecureStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<String?> read(String key) async {
    try {
      final v = await _storage.read(key: key);
      if (v != null) return v;
    } catch (_) {
      // Fall through to the Linux file fallback below, or report null.
    }
    if (Platform.isLinux) return _fileRead(key);
    return null;
  }

  /// Passing null deletes the key. Returns false when the write failed.
  Future<bool> write(String key, String? value) async {
    var ok = false;
    try {
      if (value == null) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: value);
      }
      ok = true;
    } catch (_) {
      ok = false;
    }
    if (Platform.isLinux) {
      // Keyring worked: drop any older fallback copy. Otherwise keep it here.
      if (ok) {
        await _fileWrite(key, null);
      } else {
        ok = await _fileWrite(key, value);
      }
    }
    return ok;
  }

  // ------------------------------------------------- Linux file fallback

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'secure_fallback.json'));
  }

  Future<Map<String, String>> _load(File f) async {
    try {
      if (!await f.exists()) return {};
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) return {};
      return {
        for (final e in j.entries)
          if (e.value is String) e.key.toString(): e.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  Future<String?> _fileRead(String key) async {
    try {
      return (await _load(await _file()))[key];
    } catch (_) {
      return null;
    }
  }

  Future<bool> _fileWrite(String key, String? value) async {
    try {
      final f = await _file();
      final data = await _load(f);
      if (value == null) {
        if (!data.containsKey(key)) return true; // nothing stored
        data.remove(key);
      } else {
        data[key] = value;
      }
      await f.parent.create(recursive: true);
      if (!await f.exists()) {
        await f.create();
        // Owner read/write only, before any secret is written.
        await Process.run('chmod', ['600', f.path]);
      }
      final tmp = File('${f.path}.tmp');
      await tmp.create();
      await Process.run('chmod', ['600', tmp.path]);
      await tmp.writeAsString(jsonEncode(data), flush: true);
      await tmp.rename(f.path);
      return true;
    } catch (_) {
      return false;
    }
  }
}
