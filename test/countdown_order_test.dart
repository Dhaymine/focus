import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/features/countdown/presentation/countdown_screen.dart';

CountdownRow _row(String id, DateTime target, {bool favorite = false}) {
  return CountdownRow(
    id: id,
    title: id,
    targetAt: target,
    colorValue: 0xFF7C5CFF,
    importance: 1,
    isFavorite: favorite,
    notifyEnabled: true,
    backgroundPath: null,
    updatedAt: DateTime(2026, 1, 1),
    deletedAt: null,
  );
}

void main() {
  final now = DateTime(2026, 6, 1, 12);

  test('favorites first, then nearest, then passed events last', () {
    final list = [
      _row('far', DateTime(2026, 9, 1)),
      _row('near', DateTime(2026, 6, 5)),
      _row('fav', DateTime(2026, 12, 1), favorite: true),
      _row('old', DateTime(2026, 5, 1)),
    ];
    final ids = orderCountdowns(list, now).map((c) => c.id).toList();
    expect(ids, ['fav', 'near', 'far', 'old']);
  });
}
