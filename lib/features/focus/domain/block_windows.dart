import '../../pomodoro/domain/timer_engine.dart';
import '../../pomodoro/domain/timer_plan.dart';
import '../../pomodoro/domain/timer_snapshot.dart';

/// A time range (epoch ms) during which something must be blocked.
class BlockWindow {
  const BlockWindow(this.startMs, this.endMs);

  final int startMs;
  final int endMs;

  bool contains(int t) => t >= startMs && t < endMs;

  @override
  bool operator ==(Object other) =>
      other is BlockWindow && other.startMs == startMs && other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() => 'BlockWindow($startMs, $endMs)';
}

/// Sorts and merges overlapping or touching windows.
List<BlockWindow> mergeWindows(List<BlockWindow> input) {
  if (input.isEmpty) return const [];
  final sorted = [...input]..sort((a, b) => a.startMs.compareTo(b.startMs));
  final out = <BlockWindow>[sorted.first];
  for (final w in sorted.skip(1)) {
    final last = out.last;
    if (w.startMs <= last.endMs) {
      if (w.endMs > last.endMs) {
        out[out.length - 1] = BlockWindow(last.startMs, w.endMs);
      }
    } else {
      out.add(w);
    }
  }
  return out;
}

/// Blocking windows implied by the running timer: every study segment from now
/// on (and breaks too when [includeBreaks]). A paused or idle timer blocks nothing.
List<BlockWindow> pomodoroWindows(
  TimerSnapshot s, {
  required bool includeBreaks,
}) {
  if (s.status != TimerStatus.running) return const [];
  final out = <BlockWindow>[];
  var start = s.segmentStartedAtMs;
  for (final b in TimerEngine.upcomingBoundaries(s, max: 40)) {
    final counts = includeBreaks || b.finished == SegmentType.study;
    if (counts && b.atMs > start) out.add(BlockWindow(start, b.atMs));
    start = b.atMs;
  }
  return mergeWindows(out);
}

/// What one source (manual block, Pomodoro, strict mode) wants blocked.
/// [extra] are packages that are only locked (never cut from the internet).
class SourceWindow {
  SourceWindow(this.startMs, this.endMs, this.apps, this.sites, this.extra);

  final int startMs;
  final int endMs;
  final List<String> apps;
  final List<String> sites;
  final List<String> extra;
}

/// A period during which exactly the same items are blocked.
class BlockSegment {
  const BlockSegment(
    this.startMs,
    this.endMs,
    this.apps,
    this.sites,
    this.extra,
    this.lock,
  );

  final int startMs;
  final int endMs;
  final List<String> apps;
  final List<String> sites;
  final List<String> extra;

  /// Blocked apps cannot be opened (the lock service enforces it).
  final bool lock;

  bool contains(int t) => t >= startMs && t < endMs;

  Map<String, dynamic> toJson() => {
        's': startMs,
        'e': endMs,
        'p': apps,
        'w': sites,
        'l': extra,
        'k': lock,
      };

  @override
  String toString() =>
      '$startMs-$endMs|${apps.join(',')}|${sites.join(',')}|${extra.join(',')}';
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Splits the timeline where the blocked items change. Overlapping sources
/// are united; periods with nothing to block are left out.
List<BlockSegment> buildSegments(
  List<SourceWindow> input, {
  required bool lock,
}) {
  final ws = input.where((w) => w.endMs > w.startMs).toList();
  if (ws.isEmpty) return const [];
  final points = <int>{
    for (final w in ws) ...[w.startMs, w.endMs],
  }.toList()
    ..sort();
  final out = <BlockSegment>[];
  for (var i = 0; i < points.length - 1; i++) {
    final a = points[i];
    final b = points[i + 1];
    final apps = <String>{};
    final sites = <String>{};
    final extra = <String>{};
    for (final w in ws) {
      if (w.startMs <= a && w.endMs >= b) {
        apps.addAll(w.apps);
        sites.addAll(w.sites);
        extra.addAll(w.extra);
      }
    }
    if (apps.isEmpty && sites.isEmpty && extra.isEmpty) continue;
    final seg = BlockSegment(
      a,
      b,
      apps.toList()..sort(),
      sites.toList()..sort(),
      extra.toList()..sort(),
      lock,
    );
    if (out.isNotEmpty &&
        out.last.endMs == a &&
        _same(out.last.apps, seg.apps) &&
        _same(out.last.sites, seg.sites) &&
        _same(out.last.extra, seg.extra)) {
      final last = out.last;
      out[out.length - 1] =
          BlockSegment(last.startMs, b, last.apps, last.sites, last.extra, lock);
    } else {
      out.add(seg);
    }
  }
  return out;
}
