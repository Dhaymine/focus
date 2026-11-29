import '../domain/block_windows.dart';
import '../domain/focus_models.dart';

enum BlockProblem { vpnPermission, applyFailed, noApps }

/// Platform blocking backend. Implementations never inspect or transmit traffic.
abstract class BlockingService {
  bool get supported;

  /// true when the backend runs the schedule itself (Android service).
  /// false when it only blocks "now" and the app must toggle it (Windows).
  bool get handlesSchedule;

  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<List<BlockedApp>> installedApps();
  Future<bool> apply(List<BlockedApp> apps, List<BlockWindow> windows);

  /// Returns true when blocking was removed.
  Future<bool> clear();
}

/// iOS and other platforms: per-app internet blocking is not possible.
class UnsupportedBlockingService implements BlockingService {
  const UnsupportedBlockingService();

  @override
  bool get supported => false;
  @override
  bool get handlesSchedule => false;
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<List<BlockedApp>> installedApps() async => const [];
  @override
  Future<bool> apply(List<BlockedApp> apps, List<BlockWindow> windows) async =>
      false;
  @override
  Future<bool> clear() async => true;
}
