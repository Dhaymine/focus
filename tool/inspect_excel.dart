// Shows what the app would read from a filled-in Excel timetable, without
// changing anything. Until the import preview screen exists, this is the way
// to try a real file:
//
//     dart run tool/inspect_excel.dart path/to/my-timetable.xlsx
//
// (run `flutter pub get` once first).
import 'dart:io';

import 'package:focus/features/timetable/data/excel_timetable_parser.dart';
import 'package:focus/features/timetable/domain/excel_import_models.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/features/timetable/domain/weekday_names.dart';

String _color(int? argb) => argb == null
    ? '(automatic)'
    : '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/inspect_excel.dart <file.xlsx>');
    exit(64);
  }
  final file = File(args.single);
  if (!file.existsSync()) {
    stderr.writeln('file not found: ${args.single}');
    exit(66);
  }

  final result = parseExcelTimetable(file.readAsBytesSync());
  if (result.failure != null) {
    stdout.writeln('The file could not be read: ${result.failure!.name}');
    exit(1);
  }

  final names = weekdayLabels('en');
  stdout.writeln('Columns, in sheet order: '
      '${result.dayOrder.map((d) => names[d - 1]).join(', ')}');
  stdout.writeln('');
  stdout.writeln('${result.activities.length} activities:');
  for (final a in result.activities) {
    final times = '${fmtMin(a.startMin)}-${fmtMin(a.endMin)}';
    stdout.writeln('  ${names[a.weekday - 1].padRight(9)} '
        '${times.padRight(11)} ${_color(a.colorArgb).padRight(12)} '
        '${a.explicitTime ? 'written ' : 'by cell '} '
        '${a.title}   [${a.cell}]');
  }

  stdout.writeln('');
  if (result.issues.isEmpty) {
    stdout.writeln('No problems found.');
    return;
  }
  stdout.writeln('${result.issues.length} things to know:');
  for (final severity in [
    ImportSeverity.error,
    ImportSeverity.warning,
    ImportSeverity.info,
  ]) {
    for (final i in result.issuesOf(severity)) {
      final where = i.cell == null ? '' : ' at ${i.cell}';
      final extra = i.args.isEmpty ? '' : '  ${i.args}';
      stdout.writeln('  [${severity.name}] ${i.code.name}$where$extra');
    }
  }
}
