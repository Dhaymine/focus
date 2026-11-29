import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/current_l10n.dart';
import '../../../core/services/notification_service.dart';
import 'countdown_repository.dart';

final countdownRepositoryProvider = Provider<CountdownRepository>((ref) {
  return CountdownRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(notificationServiceProvider),
    () => currentL10n(ref).eventNotifBody,
  );
});

final countdownsProvider = StreamProvider<List<CountdownRow>>(
    (ref) => ref.watch(countdownRepositoryProvider).watchAll());

/// Future events, nearest first.
final upcomingCountdownsProvider = Provider<List<CountdownRow>>((ref) {
  final all = ref.watch(countdownsProvider).valueOrNull ?? const <CountdownRow>[];
  final now = DateTime.now();
  return all.where((c) => c.targetAt.isAfter(now)).toList();
});
