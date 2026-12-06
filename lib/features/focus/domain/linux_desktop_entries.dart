import 'package:path/path.dart' as p;

import 'focus_models.dart';

/// Programs that must never be closed by the app lock: closing them would end
/// the desktop session, or FOCUS itself.
const Set<String> linuxProtectedProcesses = {
  'focus',
  'systemd',
  'init',
  'dbus-daemon',
  'sh',
  'bash',
  'Xorg',
  'Xwayland',
  'gnome-shell',
  'plasmashell',
  'kwin_x11',
  'kwin_wayland',
  'mutter',
  'cinnamon',
  'xfce4-panel',
  'mate-panel',
  'gdm',
  'sddm',
  'lightdm',
};

/// The name `pkill -x` matches: the kernel keeps only 15 characters of a
/// process name.
String linuxProcessName(String id) => id.length > 15 ? id.substring(0, 15) : id;

/// Reads one freedesktop `.desktop` file and returns the program it starts,
/// or null when it is not a launchable application.
///
/// The returned [BlockedApp.id] is the executable's base name (for example
/// `firefox`), which is also the process name used to close it.
BlockedApp? parseDesktopEntry(String text) {
  var inEntry = false;
  String? name;
  String? exec;
  var type = 'Application';
  var hidden = false;

  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    if (line.startsWith('[')) {
      if (inEntry) break; // only the main section matters
      inEntry = line == '[Desktop Entry]';
      continue;
    }
    if (!inEntry) continue;
    final eq = line.indexOf('=');
    if (eq <= 0) continue;
    final key = line.substring(0, eq).trim();
    final value = line.substring(eq + 1).trim();
    switch (key) {
      case 'Name':
        name ??= value;
      case 'Exec':
        exec ??= value;
      case 'Type':
        type = value;
      case 'NoDisplay' || 'Hidden':
        if (value.toLowerCase() == 'true') hidden = true;
    }
  }

  if (type != 'Application' || hidden || name == null || exec == null) {
    return null;
  }
  final command = execCommandName(exec);
  if (command == null) return null;
  if (linuxProtectedProcesses.contains(command)) return null;
  return BlockedApp(id: command, name: name);
}

/// Extracts the program name from an `Exec=` line, ignoring field codes
/// (`%U`), `env VAR=value` wrappers and quotes. Flatpak and Snap launchers are
/// skipped (null): their process names are not the launcher's.
String? execCommandName(String exec) {
  final tokens = _splitExec(exec);
  var i = 0;
  while (i < tokens.length) {
    final t = tokens[i];
    if (p.basename(t) == 'env') {
      i++;
      continue;
    }
    if (t.contains('=') && !t.startsWith('/')) {
      i++; // VAR=value
      continue;
    }
    break;
  }
  if (i >= tokens.length) return null;
  final name = p.basename(tokens[i]);
  if (name.isEmpty || name.startsWith('%')) return null;
  if (name == 'flatpak' || name == 'snap') return null;
  return name;
}

List<String> _splitExec(String s) {
  final out = <String>[];
  final buf = StringBuffer();
  String? quote;
  var any = false;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quote != null) {
      if (c == quote) {
        quote = null;
      } else if (c == r'\' && i + 1 < s.length) {
        buf.write(s[++i]);
      } else {
        buf.write(c);
      }
    } else if (c == '"' || c == "'") {
      quote = c;
      any = true;
    } else if (c == ' ' || c == '\t') {
      if (buf.isNotEmpty || any) out.add(buf.toString());
      buf.clear();
      any = false;
    } else {
      buf.write(c);
    }
  }
  if (buf.isNotEmpty || any) out.add(buf.toString());
  return out;
}

/// Parses many `.desktop` files: one entry per program, sorted by name.
List<BlockedApp> parseDesktopEntries(Iterable<String> files) {
  final byId = <String, BlockedApp>{};
  for (final text in files) {
    final app = parseDesktopEntry(text);
    if (app != null) byId.putIfAbsent(app.id, () => app);
  }
  return byId.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
