import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_service.dart';

/// Blocks programs with outbound Windows Firewall rules named FOCUS_BLOCK.
/// Adding and removing rules needs administrator rights, so every change runs
/// one elevated batch file (one UAC prompt).
class WindowsFirewallBlockingService implements BlockingService {
  static const ruleName = 'FOCUS_BLOCK';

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

  String _esc(String path) => path.replaceAll('%', '%%');

  @override
  Future<bool> apply(List<BlockedApp> apps, List<BlockWindow> windows) async {
    final exes = apps
        .map((a) => a.id)
        .where((path) => path.toLowerCase().endsWith('.exe'))
        .toList();
    if (exes.isEmpty) return false;
    final lines = <String>[
      '@echo off',
      'chcp 65001 >nul',
      'netsh advfirewall firewall delete rule name="$ruleName" >nul 2>&1',
      for (final path in exes)
        'netsh advfirewall firewall add rule name="$ruleName" dir=out '
            'action=block enable=yes profile=any program="${_esc(path)}"',
    ];
    final ran = await _runElevated(lines);
    return ran && await _ruleExists();
  }

  @override
  Future<bool> clear() async {
    final ran = await _runElevated([
      '@echo off',
      'chcp 65001 >nul',
      'netsh advfirewall firewall delete rule name="$ruleName" >nul 2>&1',
    ]);
    return ran && !await _ruleExists();
  }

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
