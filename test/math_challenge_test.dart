import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/focus/domain/math_challenge.dart';

void main() {
  test('answers are exact integers for every operation', () {
    final r = math.Random(1);
    for (var i = 0; i < 500; i++) {
      for (final op in MathOp.values) {
        final q = makeQuestion(r, op);
        switch (op) {
          case MathOp.add:
            expect(q.answer, q.a + q.b);
          case MathOp.sub:
            expect(q.answer, q.a - q.b);
            expect(q.answer, greaterThan(0));
          case MathOp.mul:
            expect(q.answer, q.a * q.b);
          case MathOp.div:
            expect(q.a % q.b, 0);
            expect(q.answer, q.a ~/ q.b);
        }
      }
    }
  });

  test('a challenge has three questions with three different operations', () {
    final c = makeChallenge(math.Random(7));
    expect(c.length, 3);
    expect(c.map((q) => q.op).toSet().length, 3);
  });
}
