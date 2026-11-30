import '../domain/block_windows.dart';
import '../domain/focus_models.dart';

enum BlockProblem { vpnPermission, applyFailed, noApps }

/// Platform blocking backend. Implementations never store or send your traffic.
abstract class BlockingService {
  bool get supported;

  /// true when the backend runs the schedule itself (Android service).
  /// false when it only blocks "now" and the app must toggle it (Windows).
  bool get handlesSchedule;

  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<List<BlockedApp>> installedApps();

  /// Applies the plan. [lockMessage] is shown when a locked app is opened.
  /// Backends that do not run a schedule use the segment containing "now".
  Future<bool> apply(List<BlockSegment> segments, String lockMessage);

  /// Returns true when blocking was removed.
  Future<bool> clear();

  /// Whether app locking is available (Android: accessibility service on).
  Future<bool> lockAvailable();
  Future<void> openLockSettings();

  /// Backends without a native lock (Windows) close these programs repeatedly.
  /// An empty list stops it.
  Future<void> setAppLock(List<String> ids);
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
  Future<bool> apply(List<BlockSegment> segments, String lockMessage) async =>
      false;
  @override
  Future<bool> clear() async => true;
  @override
  Future<bool> lockAvailable() async => false;
  @override
  Future<void> openLockSettings() async {}
  @override
  Future<void> setAppLock(List<String> ids) async {}
}
