import 'dart:math' as math;

/// First day of the week that contains [d]. [startWeekday] uses
/// DateTime.weekday (1 = Monday ... 7 = Sunday).
DateTime weekStartOf(DateTime d, int startWeekday) {
  final diff = (d.weekday - startWeekday + 7) % 7;
  return DateTime(d.year, d.month, d.day - diff);
}

/// First day of the week for an app language, as DateTime.weekday: Arabic
/// starts on Saturday (6), every other language on Monday (1). Arabic
/// (Morocco, [countryCode] `MA`) follows the Moroccan convention and starts on
/// Monday too. The timetable screen and the Excel template both use this one
/// rule.
int weekStartWeekdayFor(String languageCode, {String? countryCode}) =>
    languageCode == 'ar' && countryCode != 'MA'
    ? DateTime.saturday
    : DateTime.monday;

/// The seven weekdays (DateTime.weekday values) in display order for a week
/// that starts on [startWeekday]; Saturday gives 6, 7, 1, 2, 3, 4, 5.
List<int> weekdayOrder(int startWeekday) => [
  for (var i = 0; i < 7; i++) (startWeekday - 1 + i) % 7 + 1,
];

/// "09:05"; 1440 is shown as "24:00" (used for the hour labels only).
String fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// End of a slot: midnight is shown as "00:00".
String fmtEnd(int m) => fmtMin(m >= 1440 ? 0 : m);

/// Minutes from midnight of the start day. The end never goes past 24:00.
({int start, int end}) slotMinutes(DateTime start, DateTime end) {
  final s = start.hour * 60 + start.minute;
  final dur = math.max(1, end.difference(start).inMinutes);
  return (start: s, end: math.min(1440, s + dur));
}

/// A slot reduced to what the layout needs.
class SlotBox {
  const SlotBox(this.id, this.startMin, this.endMin);

  final String id;
  final int startMin;
  final int endMin;
}

class Placed {
  const Placed(this.box, this.lane, this.lanes);

  final SlotBox box;

  /// 0-based column inside its group of overlapping slots.
  final int lane;

  /// How many columns that group needs.
  final int lanes;
}

/// Places overlapping slots side by side.
List<Placed> layoutDay(List<SlotBox> input) {
  final items = [...input]
    ..sort((a, b) {
      final c = a.startMin.compareTo(b.startMin);
      return c != 0 ? c : b.endMin.compareTo(a.endMin);
    });
  final out = <Placed>[];
  var cluster = <SlotBox>[];
  var clusterEnd = 0;

  void flush() {
    if (cluster.isEmpty) return;
    final laneEnds = <int>[];
    final laneOf = <SlotBox, int>{};
    for (final b in cluster) {
      var lane = laneEnds.indexWhere((e) => e <= b.startMin);
      if (lane == -1) {
        laneEnds.add(b.endMin);
        lane = laneEnds.length - 1;
      } else {
        laneEnds[lane] = b.endMin;
      }
      laneOf[b] = lane;
    }
    for (final b in cluster) {
      out.add(Placed(b, laneOf[b]!, laneEnds.length));
    }
    cluster = [];
  }

  for (final b in items) {
    if (cluster.isNotEmpty && b.startMin >= clusterEnd) flush();
    cluster.add(b);
    clusterEnd = cluster.length == 1
        ? b.endMin
        : math.max(clusterEnd, b.endMin);
  }
  flush();
  return out;
}
