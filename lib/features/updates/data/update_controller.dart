import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'update_config.dart';
import 'update_service.dart';

final updateConfigProvider = Provider<UpdateConfig>(
  (ref) => UpdateConfig.fromEnvironment(),
);

final releaseFetcherProvider = Provider<ReleaseFetcher>(
  (ref) => fetchLatestRelease,
);

/// Latest known update state, shared by the Settings card (red dot) and the
/// Manage Updates page.
class UpdateController extends Notifier<UpdateState> {
  @override
  UpdateState build() => const UpdateState();

  Future<void> check() async {
    if (state.status == UpdateStatus.checking) return;
    final previous = state;
    state = UpdateState(
      status: UpdateStatus.checking,
      release: previous.hasUpdate ? previous.release : null,
    );
    final next = await checkForUpdate(
      config: ref.read(updateConfigProvider),
      fetch: ref.read(releaseFetcherProvider),
    );
    // A failed check never hides an update that was already found.
    state = (next.status == UpdateStatus.error && previous.hasUpdate)
        ? previous
        : next;
  }
}

final updateProvider = NotifierProvider<UpdateController, UpdateState>(
  UpdateController.new,
);
