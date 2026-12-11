import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/services/app_settings.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('SidebarState.effectiveWidth', () {
    test('hidden takes no space and compact is fixed', () {
      expect(
          SidebarState.effectiveWidth(SidebarMode.hidden, 300, 1200), 0);
      expect(SidebarState.effectiveWidth(SidebarMode.compact, 300, 1200),
          SidebarState.compactWidth);
    });

    test('expanded uses the stored width inside its limits', () {
      expect(SidebarState.effectiveWidth(SidebarMode.expanded, 280, 1200),
          280);
      expect(SidebarState.effectiveWidth(SidebarMode.expanded, 50, 1200),
          SidebarState.minWidth);
      expect(SidebarState.effectiveWidth(SidebarMode.expanded, 900, 1600),
          SidebarState.maxWidth);
    });

    test('content keeps its minimum width in a small window', () {
      final w = SidebarState.effectiveWidth(SidebarMode.expanded, 360, 700);
      expect(700 - w, greaterThanOrEqualTo(SidebarState.minContentWidth));
      expect(w, greaterThanOrEqualTo(SidebarState.minWidth));
    });

    test('too small a window falls back to icons only', () {
      expect(SidebarState.effectiveWidth(SidebarMode.expanded, 240, 560),
          SidebarState.compactWidth);
    });
  });

  group('SidebarController', () {
    test('defaults to expanded for existing users without a saved value',
        () async {
      final c = await _container({'app_theme_mode': 'dark'});
      final s = c.read(sidebarProvider);
      expect(s.mode, SidebarMode.expanded);
      expect(s.width, SidebarState.defaultWidth);
    });

    test('restores the saved mode and width', () async {
      final c = await _container(
          {'sidebar_mode': 'compact', 'sidebar_width': 300.0});
      final s = c.read(sidebarProvider);
      expect(s.mode, SidebarMode.compact);
      expect(s.width, 300);
    });

    test('persists mode and width, and clamps the width', () async {
      final c = await _container({});
      await c.read(sidebarProvider.notifier).setMode(SidebarMode.hidden);
      await c.read(sidebarProvider.notifier).setWidth(999);
      final prefs = c.read(sharedPreferencesProvider);
      expect(prefs.getString('sidebar_mode'), 'hidden');
      expect(prefs.getDouble('sidebar_width'), SidebarState.maxWidth);
    });

    test('show() returns to the mode used before hiding', () async {
      final c = await _container({});
      final n = c.read(sidebarProvider.notifier);
      await n.setMode(SidebarMode.compact);
      await n.setMode(SidebarMode.hidden);
      await n.show();
      expect(c.read(sidebarProvider).mode, SidebarMode.compact);
    });
  });
}
