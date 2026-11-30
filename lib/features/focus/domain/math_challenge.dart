import 'dart:math' as math;

enum MathOp { add, sub, mul, div }

class MathQuestion {
  const MathQuestion(this.a, this.b, this.op, this.answer);

  final int a;
  final int b;
  final MathOp op;
  final int answer;

  String get symbol => switch (op) {
        MathOp.add => '+',
        MathOp.sub => '−',
        MathOp.mul => '×',
        MathOp.div => '÷',
      };

  /// Always written left to right, for example "12 × 7".
  String get text => '$a $symbol $b';
}

MathQuestion makeQuestion(math.Random r, MathOp op) {
  switch (op) {
    case MathOp.add:
      final a = 10 + r.nextInt(90);
      final b = 10 + r.nextInt(90);
      return MathQuestion(a, b, op, a + b);
    case MathOp.sub:
      final a = 30 + r.nextInt(70);
      final b = 10 + r.nextInt(a - 10); // 10 <= b < a, so a - b > 0
      return MathQuestion(a, b, op, a - b);
    case MathOp.mul:
      final a = 3 + r.nextInt(10);
      final b = 3 + r.nextInt(10);
      return MathQuestion(a, b, op, a * b);
    case MathOp.div:
      final b = 2 + r.nextInt(11);
      final q = 2 + r.nextInt(12);
      return MathQuestion(b * q, b, op, q);
  }
}

/// Three questions using three different operations.
List<MathQuestion> makeChallenge([math.Random? random]) {
  final r = random ?? math.Random();
  final ops = [...MathOp.values]..shuffle(r);
  return [for (final op in ops.take(3)) makeQuestion(r, op)];
}
