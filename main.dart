import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/localization/generated/app_localizations.dart';
import 'core/routing/app_router.dart';
import 'core/services/app_settings.dart';
import 'core/services/mini_window_controller.dart';
import 'core/services/preferences_provider.dart';
import 'core/services/widget_sync.dart';
import 'core/theme/app_theme.dart';
import 'features/focus/data/focus_blocker.dart';
import 'features/pomodoro/data/legacy_history_migration.dart';
import 'features/pomodoro/data/timer_controller.dart';
import 'features/pomodoro/presentation/mini_window.dart';
import 'features/sync/data/sync_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
  } else if (Platform.isLinux) {
    await _initLinuxWindow();
  }
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.open();
  try {
    await migrateLegacyHistory(prefs, db);
  } catch (_) {
    // Never block startup; the migration retries on the next launch.
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: const FocusApp(),
    ),
  );
}

/// Linux: same window manager as Windows, plus a window title and a minimum
/// size (the Windows runner sets those natively). Never blocks startup.
Future<void> _initLinuxWindow() async {
  try {
    await windowManager.ensureInitialized();
    await windowManager.setTitle('FOCUS');
    await windowManager.setMinimumSize(const Size(400, 400));
  } catch (_) {
    // The window keeps the size and title set by the native runner.
  }
}

class FocusApp extends ConsumerWidget {
  const FocusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);
    final mini = ref.watch(miniWindowProvider);

    // Keep these alive for the whole app lifetime: the timer engine,
    // the Android widget updater, the app blocker and optional cloud sync.
    ref.read(timerControllerProvider);
    ref.read(widgetSyncProvider);
    ref.read(focusBlockerProvider);
    ref.read(syncControllerProvider);

    return MaterialApp.router(
      title: 'FOCUS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            Offstage(offstage: mini, child: child ?? const SizedBox()),
            if (mini) const Positioned.fill(child: MiniWindow()),
          ],
        );
      },
    );
  }
}
