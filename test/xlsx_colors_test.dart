import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/data/xlsx/xlsx_colors.dart';

/// True when every channel differs by at most [tol].
bool _close(int a, int b, [int tol = 1]) {
  for (final shift in [16, 8, 0]) {
    if (((a >> shift) & 0xFF) - ((b >> shift) & 0xFF) > tol ||
        ((b >> shift) & 0xFF) - ((a >> shift) & 0xFF) > tol) {
      return false;
    }
  }
  return true;
}

void main() {
  group('rgb attribute', () {
    test('6 and 8 digits, alpha ignored', () {
      expect(parseRgbAttribute('FFC000'), 0xFFFFC000);
      expect(parseRgbAttribute('FFFFC000'), 0xFFFFC000);
      // openpyxl writes 00 for fully opaque colors; Excel never uses alpha.
      expect(parseRgbAttribute('00FFC000'), 0xFFFFC000);
      expect(parseRgbAttribute('80FFC000'), 0xFFFFC000);
      expect(parseRgbAttribute(' ffc000 '), 0xFFFFC000);
    });

    test('anything else is not a color', () {
      expect(parseRgbAttribute(null), isNull);
      expect(parseRgbAttribute(''), isNull);
      expect(parseRgbAttribute('12345'), isNull);
      expect(parseRgbAttribute('GGGGGG'), isNull);
      expect(parseRgbAttribute('windowText'), isNull);
    });
  });

  group('indexed palette', () {
    test('64 entries with the standard colors', () {
      expect(defaultIndexedPalette.length, 64);
      expect(defaultIndexedPalette[8], 0xFF000000); // black
      expect(defaultIndexedPalette[9], 0xFFFFFFFF); // white
      expect(defaultIndexedPalette[10], 0xFFFF0000); // red
      expect(defaultIndexedPalette[12], 0xFF0000FF); // blue
      expect(defaultIndexedPalette[13], 0xFFFFFF00); // yellow
      expect(defaultIndexedPalette[63], 0xFF333333);
      for (final c in defaultIndexedPalette) {
        expect(c >> 24, 0xFF, reason: 'every entry is opaque');
      }
    });
  });

  group('theme tint (checked against LibreOffice\'s own resolution)', () {
    test('no tint changes nothing', () {
      expect(applyTint(0xFF4F81BD, 0), 0xFF4F81BD);
    });

    test('negative tint darkens white to the grays Excel shows', () {
      expect(applyTint(0xFFFFFFFF, -0.249977111117893), 0xFFBFBFBF);
      expect(applyTint(0xFFFFFFFF, -0.499984740745262), 0xFF808080);
    });

    test('positive tint lightens black', () {
      expect(_close(applyTint(0xFF000000, 0.399975585192419), 0xFF666666), isTrue);
    });

    test('Office 2007 accent 1 (4F81BD) lightened, as LibreOffice paints it', () {
      expect(_close(applyTint(0xFF4F81BD, 0.399975585192419), 0xFF95B3D7), isTrue);
      expect(_close(applyTint(0xFF4F81BD, 0.799979614258413), 0xFFDCE6F2), isTrue);
    });

    test('Office 2013 accent 1 (4472C4) lightened, as LibreOffice paints it', () {
      expect(_close(applyTint(0xFF4472C4, 0.399975585192419), 0xFF8FAADC), isTrue);
      expect(_close(applyTint(0xFF4472C4, 0.799979614258413), 0xFFDAE3F3), isTrue);
    });

    test('the result is always opaque and inside the color range', () {
      for (final base in [0xFF000000, 0xFFFFFFFF, 0xFF4F81BD, 0xFFFF0000]) {
        for (final t in [-1.0, -0.5, 0.25, 0.5, 1.0]) {
          final c = applyTint(base, t);
          expect(c >> 24, 0xFF);
          expect(c & 0xFFFFFF, lessThanOrEqualTo(0xFFFFFF));
        }
      }
    });
  });
}
