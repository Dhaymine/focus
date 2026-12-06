import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/focus/domain/linux_desktop_entries.dart';

void main() {
  group('parseDesktopEntry', () {
    test('reads name and executable', () {
      const text = '''
[Desktop Entry]
Type=Application
Name=Firefox
Name[fr]=Firefox FR
Exec=/usr/lib/firefox/firefox %u
Icon=firefox
''';
      final app = parseDesktopEntry(text);
      expect(app, isNotNull);
      expect(app!.id, 'firefox');
      expect(app.name, 'Firefox');
    });

    test('ignores actions sections and hidden entries', () {
      const withAction = '''
[Desktop Entry]
Name=Code
Exec=code --unity-launch %F

[Desktop Action new-window]
Name=New Window
Exec=code --new-window
''';
      expect(parseDesktopEntry(withAction)!.id, 'code');
      expect(
        parseDesktopEntry('[Desktop Entry]\nName=X\nExec=x\nNoDisplay=true\n'),
        isNull,
      );
      expect(
        parseDesktopEntry('[Desktop Entry]\nType=Link\nName=X\nExec=x\n'),
        isNull,
      );
    });

    test('never offers programs that must keep running', () {
      expect(parseDesktopEntry('[Desktop Entry]\nName=F\nExec=focus\n'), isNull);
      expect(
        parseDesktopEntry('[Desktop Entry]\nName=S\nExec=gnome-shell\n'),
        isNull,
      );
    });
  });

  group('execCommandName', () {
    test('strips quotes, env wrappers and field codes', () {
      expect(execCommandName('"/opt/My App/bin/myapp" --flag %U'), 'myapp');
      expect(execCommandName('env GDK_BACKEND=x11 VAR=1 telegram-desktop -- %u'),
          'telegram-desktop');
      expect(execCommandName('vlc --started-from-file %U'), 'vlc');
    });

    test('skips Flatpak and Snap launchers', () {
      expect(execCommandName('flatpak run org.gimp.GIMP'), isNull);
      expect(execCommandName('/snap/bin/snap run spotify'), isNull);
      expect(execCommandName(''), isNull);
    });
  });

  test('parseDesktopEntries de-duplicates by program and sorts by name', () {
    final apps = parseDesktopEntries([
      '[Desktop Entry]\nName=Zed\nExec=zed\n',
      '[Desktop Entry]\nName=alpha\nExec=alpha\n',
      '[Desktop Entry]\nName=Alpha duplicate\nExec=/usr/bin/alpha\n',
    ]);
    expect([for (final a in apps) a.id], ['alpha', 'zed']);
    expect(apps.first.name, 'alpha');
  });

  test('process names are cut to the 15 characters the kernel keeps', () {
    expect(linuxProcessName('firefox'), 'firefox');
    expect(linuxProcessName('telegram-desktop-long'), 'telegram-deskto');
    expect(linuxProcessName('telegram-deskto').length, 15);
  });
}
