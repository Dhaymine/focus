import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small wrapper around the platform secure storage.
/// Never throws: a missing plugin or keystore problem just reports failure.
class SecureStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  /// Passing null deletes the key. Returns false when the write failed.
  Future<bool> write(String key, String? value) async {
    try {
      if (value == null) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: value);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
