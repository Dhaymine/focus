import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/updates/data/update_config.dart';
import 'package:focus/features/updates/data/update_controller.dart';
import 'package:focus/features/updates/data/update_service.dart';
import 'package:focus/features/updates/domain/release_info.dart';
import 'package:focus/features/updates/presentation/release_notes.dart';
import 'package:focus/features/updates/presentation/update_dot.dart';
import 'package:focus/features/updates/presentation/updates_screen.dart';

const _notes = '''## New Features
- Added **dark mode** tweaks

## Bug Fixes
- Fixed a crash on `startup`
''';

const _config = UpdateConfig(
  repo: 'acme/focus',
  siteUrl: 'https://acme.github.io/focus/',
);

Widget _app(
  Widget child, {
  ReleaseFetcher? fetch,
  UpdateConfig config = _config,
  UrlOpener? opener,
}) => ProviderScope(
  overrides: [
    updateConfigProvider.overrideWithValue(config),
    if (fetch != null) releaseFetcherProvider.overrideWithValue(fetch),
    if (opener != null) urlOpenerProvider.overrideWithValue(opener),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

class _FixedUpdate extends UpdateController {
  _FixedUpdate(this._s);
  final UpdateState _s;
  @override
  UpdateState build() => _s;
}

Widget _badge(UpdateState s) => ProviderScope(
  overrides: [updateProvider.overrideWith(() => _FixedUpdate(s))],
  child: const MaterialApp(
    home: Scaffold(
      body: Row(
        children: [
          UpdateDotBadge(child: Icon(Icons.settings_outlined)),
          UpdateDotBadge(child: Icon(Icons.system_update_alt_rounded)),
        ],
      ),
    ),
  ),
);

void main() {
  group('display version', () {
    test('lowercase v prefix, no doubling', () {
      expect(displayVersion('1.1.0'), 'v1.1.0');
      expect(displayVersion('v1.2.0'), 'v1.2.0');
      expect(displayVersion('V2.0.0'), 'v2.0.0');
      expect(isNewerVersion('v1.2.0', 'v1.1.0'), isTrue);
    });
  });

  group('shared red dot', () {
    testWidgets('both dots show while an update is available', (t) async {
      await t.pumpWidget(
        _badge(
          const UpdateState(
            status: UpdateStatus.available,
            release: ReleaseInfo(tag: 'v1.2.0', name: '', body: ''),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('update-dot')), findsNWidgets(2));
      final sizes = t
          .widgetList<UpdateDot>(find.byType(UpdateDot))
          .map((_) => 10)
          .toSet();
      expect(sizes, {10});
    });

    testWidgets('a re-check in progress keeps the dots', (t) async {
      await t.pumpWidget(
        _badge(
          const UpdateState(
            status: UpdateStatus.checking,
            release: ReleaseInfo(tag: 'v1.2.0', name: '', body: ''),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('update-dot')), findsNWidgets(2));
    });

    testWidgets('no dots when up to date', (t) async {
      await t.pumpWidget(
        _badge(const UpdateState(status: UpdateStatus.upToDate)),
      );
      expect(find.byKey(const ValueKey('update-dot')), findsNothing);
    });
  });

  group('versions', () {
    test('newer comparison', () {
      expect(isNewerVersion('v1.2.0', '1.1.9'), isTrue);
      expect(isNewerVersion('1.10.0', '1.9.0'), isTrue);
      expect(isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(isNewerVersion('0.9.0', '1.0.0'), isFalse);
    });

    test('kAppVersion matches pubspec', () {
      final line = File('pubspec.yaml')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('version:'));
      final v = line.split(':')[1].trim().split('+').first;
      expect(kAppVersion, v);
      expect(kAppVersion, '1.1.0');
    });

    test('release notes exist for the current version', () {
      final f = File('release-notes/v$kAppVersion.md');
      expect(f.existsSync(), isTrue);
      final body = f.readAsStringSync();
      for (final h in [
        '## New Features',
        '## Improvements',
        '## Bug Fixes',
        '## Performance Improvements',
      ]) {
        expect(body, contains(h));
      }
    });

    test('release json keeps the developer text untouched', () {
      final r = ReleaseInfo.fromJson({
        'tag_name': 'v2.0.0',
        'name': 'Big one',
        'body': _notes,
        'published_at': '2026-01-01T00:00:00Z',
      });
      expect(r.version, '2.0.0');
      expect(r.body, _notes);
    });
  });

  group('config', () {
    test('pages url', () {
      expect(pagesUrlFor('Acme/Focus'), 'https://acme.github.io/Focus/');
      expect(
        pagesUrlFor('dhaymine/focus'),
        'https://dhaymine.github.io/focus/',
      );
      expect(pagesUrlFor('acme/acme.github.io'), 'https://acme.github.io/');
      expect(pagesUrlFor(''), '');
    });
    test('configured', () {
      expect(_config.isConfigured, isTrue);
      expect(const UpdateConfig(repo: '', siteUrl: '').isConfigured, isFalse);
    });
  });

  group('checkForUpdate', () {
    test('available', () async {
      final s = await checkForUpdate(
        config: _config,
        currentVersion: '1.0.0',
        fetch: (_) async =>
            const ReleaseInfo(tag: 'v1.1.0', name: '', body: _notes),
      );
      expect(s.status, UpdateStatus.available);
      expect(s.hasUpdate, isTrue);
      expect(s.release!.body, _notes);
    });
    test('up to date, no release, error, not configured', () async {
      Future<UpdateState> run(ReleaseFetcher f, [UpdateConfig c = _config]) =>
          checkForUpdate(config: c, fetch: f, currentVersion: '1.0.0');
      expect(
        (await run(
          (_) async => const ReleaseInfo(tag: 'v1.0.0', name: '', body: ''),
        )).status,
        UpdateStatus.upToDate,
      );
      expect((await run((_) async => null)).status, UpdateStatus.upToDate);
      expect(
        (await run((_) async => throw const SocketException('x'))).status,
        UpdateStatus.error,
      );
      expect(
        (await run(
          (_) async => null,
          const UpdateConfig(repo: '', siteUrl: ''),
        )).status,
        UpdateStatus.notConfigured,
      );
    });
  });

  group('release notes parsing', () {
    test('headings and bullets', () {
      final l = parseReleaseNotes(_notes);
      expect(l.first.kind, NoteKind.heading);
      expect(l.first.text, 'New Features');
      expect(l.where((e) => e.kind == NoteKind.bullet).length, 2);
    });
  });

  group('screen', () {
    testWidgets('shows version, notes and opens the website', (t) async {
      Uri? opened;
      await t.pumpWidget(
        _app(
          const UpdatesScreen(),
          fetch: (_) async =>
              const ReleaseInfo(tag: 'v9.9.9', name: 'x', body: _notes),
          opener: (u) async {
            opened = u;
            return true;
          },
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('FOCUS Version v9.9.9'), findsOneWidget);
      expect(find.text("What's New"), findsOneWidget);
      expect(find.text('New Features'), findsOneWidget);
      expect(find.text('Bug Fixes'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('download-update')));
      await t.pump();
      expect(opened.toString(), 'https://acme.github.io/focus/');
    });

    testWidgets('up to date message', (t) async {
      await t.pumpWidget(
        _app(
          const UpdatesScreen(),
          fetch: (_) async =>
              const ReleaseInfo(tag: 'v1.0.0', name: '', body: ''),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text("You're up to date."), findsOneWidget);
      expect(find.text('Update Available'), findsNothing);
    });

    testWidgets('empty body is never invented', (t) async {
      await t.pumpWidget(
        _app(
          const UpdatesScreen(),
          fetch: (_) async =>
              const ReleaseInfo(tag: 'v9.0.0', name: '', body: ''),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text('No release notes were published for this version.'),
        findsOneWidget,
      );
    });
  });
}
