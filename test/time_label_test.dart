import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';

void main() {
  test('an end at midnight is shown as 00:00', () {
    expect(fmtEnd(1440), '00:00');
    expect(fmtEnd(600), '10:00');
    expect(fmtMin(1440), '24:00'); // internal helper is unchanged
  });
}
