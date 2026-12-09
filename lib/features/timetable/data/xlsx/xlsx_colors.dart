/// Color maths for reading Excel fills: the default indexed palette, the
/// theme "tint" adjustment, and the RGB attribute formats found in the wild.
/// Pure Dart.
library;

/// Excel's default indexed palette: entries 0-63, as 0xFFRRGGBB. (Indexes 64
/// and 65 are the system foreground / background and mean "automatic".)
const List<int> defaultIndexedPalette = [
  0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00, 0xFFFF00FF, 0xFF00FFFF,
  0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00, 0xFFFF00FF, 0xFF00FFFF,
  0xFF800000, 0xFF008000, 0xFF000080, 0xFF808000, 0xFF800080, 0xFF008080, 0xFFC0C0C0, 0xFF808080,
  0xFF9999FF, 0xFF993366, 0xFFFFFFCC, 0xFFCCFFFF, 0xFF660066, 0xFFFF8080, 0xFF0066CC, 0xFFCCCCFF,
  0xFF000080, 0xFFFF00FF, 0xFFFFFF00, 0xFF00FFFF, 0xFF800080, 0xFF800000, 0xFF008080, 0xFF0000FF,
  0xFF00CCFF, 0xFFCCFFFF, 0xFFCCFFCC, 0xFFFFFF99, 0xFF99CCFF, 0xFFFF99CC, 0xFFCC99FF, 0xFFFFCC99,
  0xFF3366FF, 0xFF33CCCC, 0xFF99CC00, 0xFFFFCC00, 0xFFFF9900, 0xFFFF6600, 0xFF666699, 0xFF969696,
  0xFF003366, 0xFF339966, 0xFF003300, 0xFF333300, 0xFF993300, 0xFF993366, 0xFF333399, 0xFF333333,
];

/// Reads the `rgb` attribute of a color element: "FFC000" (6 digits) or
/// "FFFFC000" / "00FFC000" (8 digits). The alpha byte is IGNORED: Excel never
/// uses it, and libraries such as openpyxl write 00 for fully opaque colors.
/// Returns 0xFFRRGGBB, or null when the text is not a color.
int? parseRgbAttribute(String? value) {
  if (value == null) return null;
  final v = value.trim();
  if (v.length != 6 && v.length != 8) return null;
  final n = int.tryParse(v.substring(v.length - 6), radix: 16);
  if (n == null) return null;
  return 0xFF000000 | n;
}

List<double> _rgbToHls(double r, double g, double b) {
  final maxc = [r, g, b].reduce((a, c) => a > c ? a : c);
  final minc = [r, g, b].reduce((a, c) => a < c ? a : c);
  final sumc = maxc + minc;
  final rangec = maxc - minc;
  final l = sumc / 2.0;
  if (minc == maxc) return [0.0, l, 0.0];
  final s = l <= 0.5 ? rangec / sumc : rangec / (2.0 - maxc - minc);
  final rc = (maxc - r) / rangec;
  final gc = (maxc - g) / rangec;
  final bc = (maxc - b) / rangec;
  double h;
  if (r == maxc) {
    h = bc - gc;
  } else if (g == maxc) {
    h = 2.0 + rc - bc;
  } else {
    h = 4.0 + gc - rc;
  }
  return [(h / 6.0) % 1.0, l, s];
}

double _hue(double m1, double m2, double hue) {
  final h = hue % 1.0;
  if (h < 1.0 / 6.0) return m1 + (m2 - m1) * h * 6.0;
  if (h < 0.5) return m2;
  if (h < 2.0 / 3.0) return m1 + (m2 - m1) * (2.0 / 3.0 - h) * 6.0;
  return m1;
}

List<double> _hlsToRgb(double h, double l, double s) {
  if (s == 0.0) return [l, l, l];
  final m2 = l <= 0.5 ? l * (1.0 + s) : l + s - (l * s);
  final m1 = 2.0 * l - m2;
  return [
    _hue(m1, m2, h + 1.0 / 3.0),
    _hue(m1, m2, h),
    _hue(m1, m2, h - 1.0 / 3.0),
  ];
}

int _channel(double v) {
  final n = (v * 255.0).round();
  return n < 0 ? 0 : (n > 255 ? 255 : n);
}

/// Excel's theme "tint": a negative tint darkens (lightness * (1 + tint)), a
/// positive one lightens (lightness * (1 - tint) + tint), in HLS space. This
/// matches LibreOffice's own result exactly except for at most one unit in a
/// channel, from rounding. [rgb] and the result are 0xFFRRGGBB.
int applyTint(int rgb, double tint) {
  if (tint == 0.0) return 0xFF000000 | (rgb & 0xFFFFFF);
  final hls = _rgbToHls(
    ((rgb >> 16) & 0xFF) / 255.0,
    ((rgb >> 8) & 0xFF) / 255.0,
    (rgb & 0xFF) / 255.0,
  );
  var l = tint < 0.0 ? hls[1] * (1.0 + tint) : hls[1] * (1.0 - tint) + tint;
  if (l < 0.0) l = 0.0;
  if (l > 1.0) l = 1.0;
  final out = _hlsToRgb(hls[0], l, hls[2]);
  return 0xFF000000 |
      (_channel(out[0]) << 16) |
      (_channel(out[1]) << 8) |
      _channel(out[2]);
}
