import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import '../domain/linux_desktop_entries.dart';
import 'blocking_service.dart';

/// Linux focus blocking.
///
/// * Programs: closed with `pkill -x` every 2 seconds while blocking (same
///   approach as the Windows backend). Per-program network rules are not
///   available to an unprivileged desktop app, so the program is closed
///   instead of cut from the internet.
/// * Websites: lines tagged `# FOCUS_BLOCK` in /etc/hosts. Writing the file
///   needs root, so each change is one `pkexec` (polkit) prompt. /etc/hosts is
///   backed up once as /etc/hosts.focus.bak.
class LinuxBlockingService implements BlockingService {
  static const marker = '# FOCUS_BLOCK';
  static const _hostsPath = '/etc/hosts';

  Timer? _lockTimer;
  String _lockKey = '';

  @override
  bool get supported => true;
  @override
  bool get handlesSchedule => false;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> lockAvailable() async => true;
  @override
  Future<void> openLockSettings() async {}

  // ------------------------------------------------------- installed apps

  @override
  Future<List<BlockedApp>> installedApps() async {
    final dirs = <String>{
      '/usr/share/applications',
      '/usr/local/share/applications',
    };
    final home = Platform.environment['HOME'];
    final dataHome = Platform.environment['XDG_DATA_HOME'] ??
        (home == null ? null : p.join(home, '.local', 'share'));
    if (dataHome != null) dirs.add(p.join(dataHome, 'applications'));
    final dataDirs = Platform.environment['XDG_DATA_DIRS'];
    if (dataDirs != null) {
      for (final d in dataDirs.split(':')) {
        if (d.isNotEmpty) dirs.add(p.join(d, 'applications'));
      }
    }

    final texts = <String>[];
    for (final path in dirs) {
      final dir = Directory(path);
      try {
        if (!await dir.exists()) continue;
        await for (final e in dir.list(followLinks: true)) {
          if (e is File && e.path.endsWith('.desktop')) {
            try {
              texts.add(await e.readAsString());
            } catch (_) {
              // Unreadable entry: skip it.
            }
          }
        }
      } catch (_) {
        // Directory not readable: skip it.
      }
    }
    return parseDesktopEntries(texts);
  }

  // ---------------------------------------------------------------- apply

  /// Pure: the shell script that rewrites /etc/hosts for [sites]
  /// (already normalised domains). An empty list only removes old entries.
  static String hostsScript(List<String> sites) {
    final b = StringBuffer()
      ..writeln('H=$_hostsPath')
      ..writeln('B=$_hostsPath.focus.bak')
      ..writeln(r'[ -f "$B" ] || cp -p "$H" "$B"')
      ..writeln(r'T=$(mktemp)')
      ..writeln('grep -v \'$marker\' "\$H" > "\$T" || true');
    for (final d in sites) {
      for (final host in [d, 'www.$d']) {
        b.writeln("printf '%s\\n' '0.0.0.0 $host $marker' >> \"\$T\"");
        b.writeln("printf '%s\\n' ':: $host $marker' >> \"\$T\"");
      }
    }
    b
      ..writeln(r'cat "$T" > "$H"')
      ..writeln(r'rm -f "$T"')
      ..writeln('resolvectl flush-caches >/dev/null 2>&1 || true')
      ..writeln('nscd -i hosts >/dev/null 2>&1 || true');
    return b.toString();
  }

  @override
  Future<bool> apply(List<BlockSegment> segments, String lockMessage) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    BlockSegment? cur;
    for (final s in segments) {
      if (s.contains(now)) cur = s;
    }
    if (cur == null) return false;

    final sites = cur.sites.map(normalizeSite).whereType<String>().toList();
    if (cur.apps.isEmpty && sites.isEmpty) return false;
    // Programs need no privileges: the lock loop (setAppLock) handles them.
    if (sites.isEmpty) return true;

    if (!await _runPrivileged(hostsScript(sites))) return false;
    return _hostsHasMarker();
  }

  @override
  Future<bool> clear() async {
    await setAppLock(const []);
    // No prompt when nothing of ours is in the file.
    if (!await _hostsHasMarker()) return true;
    final ran = await _runPrivileged(hostsScript(const []));
    return ran && !await _hostsHasMarker();
  }

  // ------------------------------------------------------------- app lock

  @override
  Future<void> setAppLock(List<String> ids) async {
    final names = <String>{
      for (final id in ids)
        if (id.isNotEmpty && !linuxProtectedProcesses.contains(p.basename(id)))
          linuxProcessName(p.basename(id)),
    }.toList()
      ..sort();
    final key = names.join('|');
    if (key == _lockKey) return;
    _lockKey = key;
    _lockTimer?.cancel();
    _lockTimer = null;
    if (names.isEmpty) return;
    unawaited(_killAll(names));
    _lockTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_killAll(names)),
    );
  }

  Future<void> _killAll(List<String> names) async {
    for (final n in names) {
      try {
        // -x: exact process name, so "code" never matches "codec-tool".
        // Only the user's own processes can be signalled.
        await Process.run('pkill', ['-x', n]);
      } catch (_) {
        // pkill missing or nothing running.
      }
    }
  }

  // --------------------------------------------------------------- helpers

  Future<bool> _hostsHasMarker() async {
    try {
      return (await File(_hostsPath).readAsString()).contains(marker);
    } catch (_) {
      return false;
    }
  }

  /// Runs [script] as root through polkit. The script is passed as an
  /// argument (not a temp file) so no other process can swap it between the
  /// password prompt and its execution.
  Future<bool> _runPrivileged(String script) async {
    try {
      final r = await Process.run('pkexec', ['/bin/sh', '-c', script]);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
