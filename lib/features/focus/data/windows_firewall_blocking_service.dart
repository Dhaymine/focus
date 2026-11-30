import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_service.dart';

/// Windows: outbound firewall rules named FOCUS_BLOCK (programs), lines tagged
/// "# FOCUS_BLOCK" in the hosts file (websites), and a loop that closes locked
/// programs. Rules and hosts need administrator rights, so every change runs
/// one elevated batch file (one UAC prompt). hosts is backed up once as
/// hosts.focus.bak.
class WindowsFirewallBlockingService implements BlockingService {
  static const ruleName = 'FOCUS_BLOCK';
  static const _marker = '# FOCUS_BLOCK';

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
  Future<List<BlockedApp>> installedApps() async => const [];
  @override
  Future<bool> lockAvailable() async => true;
  @override
  Future<void> openLockSettings() async {}

  String _esc(String path) => path.replaceAll('%', '%%');

  static const _hostsSetup = [
    'set "HOSTS=%SystemRoot%\\System32\\drivers\\etc\\hosts"',
    'if not exist "%HOSTS%.focus.bak" copy "%HOSTS%" "%HOSTS%.focus.bak" >nul',
    'findstr /v /c:"$_marker" "%HOSTS%" > "%TEMP%\\focus_hosts.tmp"',
    'copy /y "%TEMP%\\focus_hosts.tmp" "%HOSTS%" >nul',
  ];

  @override
  Future<bool> apply(List<BlockSegment> segments, String lockMessage) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    BlockSegment? cur;
    for (final s in segments) {
      if (s.contains(now)) cur = s;
    }
    if (cur == null) return false;

    final exes =
        cur.apps.where((path) => path.toLowerCase().endsWith('.exe')).toList();
    final sites = cur.sites.map(normalizeSite).whereType<String>().toList();
    if (exes.isEmpty && sites.isEmpty) return false;

    final lines = <String>[
      '@echo off',
      'chcp 65001 >nul',
      'netsh advfirewall firewall delete rule name="$ruleName" >nul 2>&1',
      ..._hostsSetup,
      for (final path in exes)
        'netsh advfirewall firewall add rule name="$ruleName" dir=out '
            'action=block enable=yes profile=any program="${_esc(path)}"',
      for (final d in sites) ...[
        'echo 0.0.0.0 $d $_marker>>"%HOSTS%"',
        'echo 0.0.0.0 www.$d $_marker>>"%HOSTS%"',
        'echo :: $d $_marker>>"%HOSTS%"',
        'echo :: www.$d $_marker>>"%HOSTS%"',
      ],
      'ipconfig /flushdns >nul',
    ];
    final ran = await _runElevated(lines);
    if (!ran) return false;
    if (exes.isNotEmpty && !await _ruleExists()) return false;
    if (sites.isNotEmpty && !await _hostsHasMarker()) return false;
    return true;
  }

  @override
  Future<bool> clear() async {
    await setAppLock(const []);
    final ran = await _runElevated([
      '@echo off',
      'chcp 65001 >nul',
      'netsh advfirewall firewall delete rule name="$ruleName" >nul 2>&1',
      ..._hostsSetup,
      'ipconfig /flushdns >nul',
    ]);
    return ran && !await _ruleExists() && !await _hostsHasMarker();
  }

  // ------------------------------------------------------------- app lock

  @override
  Future<void> setAppLock(List<String> ids) async {
    final names = <String>{
      for (final id in ids)
        if (id.toLowerCase().endsWith('.exe')) p.basename(id).toLowerCase(),
    }.where((n) => n != 'focus.exe').toList()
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
        await Process.run('taskkill', ['/F', '/IM', n]);
      } catch (_) {
        // Not running, or it needs administrator rights.
      }
    }
  }

  // ---------------------------------------------------------------- checks

  Future<bool> _ruleExists() async {
    try {
      final r = await Process.run(
        'netsh',
        ['advfirewall', 'firewall', 'show', 'rule', 'name=$ruleName'],
      );
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _hostsHasMarker() async {
    try {
      final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
      final file = File(p.join(root, 'System32', 'drivers', 'etc', 'hosts'));
      return (await file.readAsString()).contains(_marker);
    } catch (_) {
      return false;
    }
  }

  List<int> _utf16le(String s) {
    final bytes = <int>[];
    for (final u in s.codeUnits) {
      bytes.add(u & 0xff);
      bytes.add(u >> 8);
    }
    return bytes;
  }

  Future<bool> _runElevated(List<String> lines) async {
    try {
      final dir = await getTemporaryDirectory();
      final bat = File(p.join(dir.path, 'focus_firewall.bat'));
      await bat.writeAsString(lines.join('\r\n'), encoding: utf8);
      final path = bat.path.replaceAll("'", "''");
      final script = "try { Start-Process -FilePath 'cmd.exe' "
          "-ArgumentList '/c \"$path\"' -Verb RunAs -Wait "
          "-WindowStyle Hidden; exit 0 } catch { exit 1 }";
      final r = await Process.run('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-EncodedCommand',
        base64.encode(_utf16le(script)),
      ]);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
