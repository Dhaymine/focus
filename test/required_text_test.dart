import 'package:flutter_test/flutter_test.dart';
import 'package:focus/shared/validation/required_text.dart';

void main() {
  test('blank values do not count as text', () {
    expect(hasText(null), isFalse);
    expect(hasText(''), isFalse);
    expect(hasText('   '), isFalse);
    expect(hasText('\n\t  '), isFalse);
  });

  test('anything with a visible character counts as text', () {
    expect(hasText('a'), isTrue);
    expect(hasText('  Buy milk  '), isTrue);
    expect(hasText('مهمة'), isTrue);
  });
}
