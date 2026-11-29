import '../../pomodoro/domain/timer_engine.dart';
import '../../pomodoro/domain/timer_plan.dart';
import '../../pomodoro/domain/timer_snapshot.dart';

/// A time range (epoch ms) during which apps must be blocked.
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
      if (w.endMs > last.endMs) out[out.length - 1] = BlockWindow(last.startMs, w.endMs);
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
