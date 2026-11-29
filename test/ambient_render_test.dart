import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/sounds/data/ambient_sounds.dart';

void main() {
  test('every ambient sound renders a valid 16 second WAV', () {
    for (final id in AmbientSounds.ids) {
      final bytes = renderAmbient(id);
      expect(bytes.length, 44 + 22050 * 16 * 2, reason: id);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF', reason: id);
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE', reason: id);
      expect(bytes.sublist(44).any((b) => b != 0), isTrue, reason: id);
    }
  });
}
