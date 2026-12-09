import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'xlsx_colors.dart';

/// Reads the parts of an .xlsx file the timetable import needs: cell text,
/// merged ranges, and the fill color of every cell (plain RGB, theme colors
/// with tint, and indexed colors). Pure Dart; it never throws anything but
/// [XlsxFormatException].
///
/// Everything is looked up by LOCAL element name, so files whose XML uses
/// unusual namespace prefixes (as some generators write) read the same.

/// Why a file could not be opened.
enum XlsxProblem {
  /// Not a zip at all (CSV, image, empty), or a zip that is not a workbook.
  notAnXlsx,

  /// A spreadsheet, but an old .xls, a password-protected file, or .ods.
  unsupported,

  /// Damaged or truncated.
  corrupt,

  /// File or contents unreasonably large.
  tooLarge,
}

class XlsxFormatException implements Exception {
  const XlsxFormatException(this.problem, [this.detail = '']);

  final XlsxProblem problem;
  final String detail;

  @override
  String toString() => 'XlsxFormatException(${problem.name}'
      '${detail.isEmpty ? '' : ': $detail'})';
}

/// A rectangle of cells, 1-based and inclusive: "B20:B23".
class XlsxRange {
  const XlsxRange(this.row1, this.col1, this.row2, this.col2);

  final int row1;
  final int col1;
  final int row2;
  final int col2;

  bool contains(int row, int col) =>
      row >= row1 && row <= row2 && col >= col1 && col <= col2;

  bool get isSingleCell => row1 == row2 && col1 == col2;

  String get ref {
    final a = '${columnName(col1)}$row1';
    return isSingleCell ? a : '$a:${columnName(col2)}$row2';
  }

  @override
  String toString() => ref;
}

/// 1 -> A, 27 -> AA.
String columnName(int col) {
  var n = col;
  final chars = <String>[];
  while (n > 0) {
    chars.add(String.fromCharCode(65 + (n - 1) % 26));
    n = (n - 1) ~/ 26;
  }
  return chars.reversed.join();
}

enum XlsxCellKind { text, number, dateTime, error, boolean }

class XlsxCell {
  const XlsxCell(this.row, this.col, this.kind, this.text, this.style);

  final int row;
  final int col;
  final XlsxCellKind kind;

  /// The text, or the number written out; empty for an empty cell.
  final String text;

  /// Index of the cell format (carries the fill color).
  final int style;

  String get ref => '${columnName(col)}$row';
}

class XlsxSheetData {
  XlsxSheetData(this.name, this.cells, this.merges);

  final String name;
  final Map<int, XlsxCell> cells;
  final List<XlsxRange> merges;

  static int key(int row, int col) => row * 100000 + col;

  XlsxCell? cell(int row, int col) => cells[key(row, col)];
}

/// The visible fill of a cell.
class FillInfo {
  const FillInfo(this.argb, {this.unsupported = false});

  /// 0xFFRRGGBB of a solid fill; null when the cell has no fill (or an
  /// "automatic" one).
  final int? argb;

  /// True when the cell has a fill that is not a plain color (a pattern or a
  /// gradient), or a color that could not be resolved.
  final bool unsupported;

  static const none = FillInfo(null);
}

class _ColorDef {
  const _ColorDef({
    this.rgb,
    this.theme,
    this.indexed,
    this.tint = 0,
    this.auto = false,
  });

  final String? rgb;
  final int? theme;
  final int? indexed;
  final double tint;
  final bool auto;
}

class _FillDef {
  const _FillDef(this.kind, [this.color]);

  /// 'none', 'solid', 'pattern' or 'gradient'.
  final String kind;
  final _ColorDef? color;
}

Iterable<XmlElement> _all(XmlNode n, String local) =>
    n.descendantElements.where((e) => e.name.local == local);

Iterable<XmlElement> _kids(XmlNode n, String local) =>
    n.childElements.where((e) => e.name.local == local);

XmlElement? _first(Iterable<XmlElement> it) => it.isEmpty ? null : it.first;

final RegExp _escape = RegExp(r'_x([0-9A-Fa-f]{4})_');

/// Excel escapes characters XML cannot hold as _x000D_ ("_" as _x005F_).
String _unescape(String s) => s.contains('_x')
    ? s.replaceAllMapped(
        _escape, (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
    : s;

/// Text of a shared-string or inline-string item: its plain text or all its
/// rich-text runs, without the phonetic (furigana) runs.
String _itemText(XmlElement item) {
  final b = StringBuffer();
  for (final c in item.childElements) {
    final n = c.name.local;
    if (n == 't') {
      b.write(c.innerText);
    } else if (n == 'r') {
      for (final t in _kids(c, 't')) {
        b.write(t.innerText);
      }
    }
  }
  return _unescape(b.toString());
}

const Set<int> _dateFormatIds = {
  14, 15, 16, 17, 18, 19, 20, 21, 22, //
  27, 28, 29, 30, 31, 32, 33, 34, 35, 36,
  45, 46, 47, 50, 51, 52, 53, 54, 55, 56, 57, 58,
};

final RegExp _quoted = RegExp(r'"[^"]*"|\[[^\]]*\]|\\.');

bool _looksLikeDateFormat(String code) =>
    RegExp(r'[ymdhs]', caseSensitive: false)
        .hasMatch(code.replaceAll(_quoted, ''));

/// Cell formats: fills, colors, and which formats are dates.
class XlsxStyles {
  XlsxStyles._(
    this._fills,
    this._xfFill,
    this._xfNumFmt,
    this._customFormats,
    this._theme,
    this._palette,
  );

  final List<_FillDef> _fills;
  final List<int> _xfFill;
  final List<int> _xfNumFmt;
  final Map<int, String> _customFormats;
  final List<int?> _theme;
  final List<int> _palette;

  static const Map<String, int> _themeIndex = {
    'lt1': 0,
    'dk1': 1,
    'lt2': 2,
    'dk2': 3,
    'accent1': 4,
    'accent2': 5,
    'accent3': 6,
    'accent4': 7,
    'accent5': 8,
    'accent6': 9,
    'hlink': 10,
    'folHlink': 11,
  };

  static XlsxStyles parse(XmlDocument? styles, XmlDocument? theme) {
    // Theme colors, in the order Excel's theme="N" attribute uses.
    final themeColors = List<int?>.filled(12, null);
    if (theme != null) {
      final scheme = _first(_all(theme, 'clrScheme'));
      if (scheme != null) {
        for (final c in scheme.childElements) {
          final i = _themeIndex[c.name.local];
          if (i == null) continue;
          final v = _first(c.childElements);
          if (v == null) continue;
          final hex = v.getAttribute('val') ?? v.getAttribute('lastClr');
          // sysClr (windowText / window) carries its color in lastClr.
          themeColors[i] = parseRgbAttribute(v.name.local == 'sysClr'
              ? (v.getAttribute('lastClr') ?? hex)
              : hex);
        }
      }
    }

    final palette = List<int>.of(defaultIndexedPalette);
    final fills = <_FillDef>[];
    final xfFill = <int>[];
    final xfNumFmt = <int>[];
    final custom = <int, String>{};

    if (styles != null) {
      // A file may replace the indexed palette.
      final custom0 = _first(_all(styles, 'indexedColors'));
      if (custom0 != null) {
        var i = 0;
        for (final c in _kids(custom0, 'rgbColor')) {
          final v = parseRgbAttribute(c.getAttribute('rgb'));
          if (v != null && i < palette.length) palette[i] = v;
          i++;
        }
      }
      for (final nf in _all(styles, 'numFmt')) {
        final id = int.tryParse(nf.getAttribute('numFmtId') ?? '');
        final code = nf.getAttribute('formatCode');
        if (id != null && code != null) custom[id] = code;
      }
      final fillsEl = _first(_all(styles, 'fills'));
      if (fillsEl != null) {
        for (final f in _kids(fillsEl, 'fill')) {
          fills.add(_parseFill(f));
        }
      }
      final xfs = _first(_all(styles, 'cellXfs'));
      if (xfs != null) {
        for (final xf in _kids(xfs, 'xf')) {
          xfFill.add(int.tryParse(xf.getAttribute('fillId') ?? '') ?? 0);
          xfNumFmt.add(int.tryParse(xf.getAttribute('numFmtId') ?? '') ?? 0);
        }
      }
    }
    return XlsxStyles._(fills, xfFill, xfNumFmt, custom, themeColors, palette);
  }

  static _ColorDef? _colorOf(XmlElement? e) {
    if (e == null) return null;
    final auto = e.getAttribute('auto');
    return _ColorDef(
      rgb: e.getAttribute('rgb'),
      theme: int.tryParse(e.getAttribute('theme') ?? ''),
      indexed: int.tryParse(e.getAttribute('indexed') ?? ''),
      tint: double.tryParse(e.getAttribute('tint') ?? '') ?? 0,
      auto: auto == '1' || auto == 'true',
    );
  }

  static _FillDef _parseFill(XmlElement fill) {
    if (_first(_kids(fill, 'gradientFill')) != null) {
      return const _FillDef('gradient');
    }
    final p = _first(_kids(fill, 'patternFill'));
    if (p == null) return const _FillDef('none');
    final type = p.getAttribute('patternType') ?? 'none';
    // gray125 is the placeholder every file carries in slot 1: not a fill.
    if (type == 'none' || type == 'gray125') return const _FillDef('none');
    if (type != 'solid') return const _FillDef('pattern');
    final fg = _colorOf(_first(_kids(p, 'fgColor')));
    final bg = _colorOf(_first(_kids(p, 'bgColor')));
    // For a solid fill the visible color is the FOREGROUND color. (Some
    // writers leave it out and only fill the background color.)
    final useBg = fg == null && bg != null && bg.indexed != 64 && bg.indexed != 65;
    return _FillDef('solid', useBg ? bg : fg);
  }

  int? _resolve(_ColorDef c) {
    if (c.rgb != null) return parseRgbAttribute(c.rgb);
    final t = c.theme;
    if (t != null) {
      if (t < 0 || t >= _theme.length) return null;
      final base = _theme[t];
      return base == null ? null : applyTint(base, c.tint);
    }
    final i = c.indexed;
    if (i != null) {
      // 64 / 65 are the system foreground / background: "automatic".
      return (i >= 0 && i < _palette.length) ? _palette[i] : null;
    }
    return null;
  }

  /// The visible fill of the cell format [style].
  FillInfo fillOf(int style) {
    if (style < 0 || style >= _xfFill.length) return FillInfo.none;
    final id = _xfFill[style];
    if (id < 0 || id >= _fills.length) return FillInfo.none;
    final f = _fills[id];
    switch (f.kind) {
      case 'none':
        return FillInfo.none;
      case 'solid':
        final c = f.color;
        if (c == null) return const FillInfo(null, unsupported: true);
        if (c.auto) return FillInfo.none;
        final rgb = _resolve(c);
        if (rgb != null) return FillInfo(rgb);
        // indexed 64 / 65 = automatic: no color; anything else is unresolved.
        final automatic = c.indexed == 64 || c.indexed == 65;
        return automatic ? FillInfo.none : const FillInfo(null, unsupported: true);
      default:
        return const FillInfo(null, unsupported: true);
    }
  }

  /// True when the number format of [style] shows a date or a time.
  bool isDateTime(int style) {
    if (style < 0 || style >= _xfNumFmt.length) return false;
    final id = _xfNumFmt[style];
    if (_dateFormatIds.contains(id)) return true;
    final code = _customFormats[id];
    return code != null && _looksLikeDateFormat(code);
  }
}

/// An opened workbook.
class XlsxWorkbook {
  XlsxWorkbook._(
    this._files,
    this._sheets,
    this.styles,
    this._shared,
    this.keywords,
  );

  static const int maxFileBytes = 20 * 1024 * 1024;
  static const int maxUnpackedBytes = 120 * 1024 * 1024;
  static const String _nsRel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

  final Map<String, ArchiveFile> _files;
  final List<({String name, String path})> _sheets;
  final XlsxStyles styles;
  final List<String> _shared;

  /// The file's "keywords" property (where the template records its columns).
  final String? keywords;

  List<String> get sheetNames => [for (final s in _sheets) s.name];

  static String _text(ArchiveFile f) {
    var s = utf8.decode(f.content as List<int>, allowMalformed: true);
    if (s.isNotEmpty && s.codeUnitAt(0) == 0xFEFF) s = s.substring(1);
    return s;
  }

  static XmlDocument _xml(ArchiveFile f) {
    try {
      return XmlDocument.parse(_text(f));
    } catch (_) {
      throw XlsxFormatException(XlsxProblem.corrupt, f.name);
    }
  }

  static String _resolvePath(String target) {
    final t = target.replaceAll('\\', '/');
    if (t.startsWith('/')) return t.substring(1);
    final out = <String>[];
    for (final part in 'xl/$t'.split('/')) {
      if (part == '..') {
        if (out.isNotEmpty) out.removeLast();
      } else if (part != '.' && part.isNotEmpty) {
        out.add(part);
      }
    }
    return out.join('/');
  }

  /// Opens [bytes] or throws [XlsxFormatException].
  static XlsxWorkbook open(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const XlsxFormatException(XlsxProblem.tooLarge);
    }
    // The signature of an old .xls (and of a password-protected .xlsx, which
    // is stored in the same container).
    if (bytes.length >= 4 &&
        bytes[0] == 0xD0 &&
        bytes[1] == 0xCF &&
        bytes[2] == 0x11 &&
        bytes[3] == 0xE0) {
      throw const XlsxFormatException(
          XlsxProblem.unsupported, 'old .xls or password-protected');
    }
    // "PK": every zip starts with it.
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      throw const XlsxFormatException(XlsxProblem.notAnXlsx, 'not a zip');
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const XlsxFormatException(XlsxProblem.corrupt, 'zip');
    }

    final files = <String, ArchiveFile>{};
    var unpacked = 0;
    for (final f in archive.files) {
      if (!f.isFile) continue;
      unpacked += f.size;
      files[f.name.replaceAll('\\', '/').toLowerCase()] = f;
    }
    if (unpacked > maxUnpackedBytes) {
      throw const XlsxFormatException(XlsxProblem.tooLarge, 'unpacked size');
    }

    final wbFile = files['xl/workbook.xml'];
    if (wbFile == null) {
      final mime = files['mimetype'];
      if (mime != null &&
          _text(mime).startsWith('application/vnd.oasis.opendocument')) {
        throw const XlsxFormatException(XlsxProblem.unsupported, 'ods');
      }
      throw const XlsxFormatException(XlsxProblem.notAnXlsx, 'no workbook');
    }

    // Sheets, in workbook order.
    final wb = _xml(wbFile);
    final relFile = files['xl/_rels/workbook.xml.rels'];
    final targets = <String, String>{};
    if (relFile != null) {
      for (final r in _all(_xml(relFile), 'Relationship')) {
        final id = r.getAttribute('Id');
        final target = r.getAttribute('Target');
        final type = r.getAttribute('Type') ?? '';
        if (id != null && target != null && type.endsWith('/worksheet')) {
          targets[id] = _resolvePath(target);
        }
      }
    }
    final sheets = <({String name, String path})>[];
    var n = 0;
    for (final s in _all(wb, 'sheet')) {
      n++;
      final name = s.getAttribute('name') ?? 'Sheet$n';
      final rid = s.getAttribute('id', namespace: _nsRel);
      final path = (rid != null ? targets[rid] : null) ??
          'xl/worksheets/sheet$n.xml';
      sheets.add((name: name, path: path));
    }
    if (sheets.isEmpty) {
      throw const XlsxFormatException(XlsxProblem.notAnXlsx, 'no sheets');
    }

    final stylesFile = files['xl/styles.xml'];
    final themeFile = files['xl/theme/theme1.xml'];
    XmlDocument? themeDoc;
    if (themeFile != null) {
      try {
        themeDoc = XmlDocument.parse(_text(themeFile));
      } catch (_) {
        themeDoc = null; // a broken theme only costs theme colors
      }
    }
    final styles = XlsxStyles.parse(
        stylesFile == null ? null : _xml(stylesFile), themeDoc);

    final shared = <String>[];
    final sst = files['xl/sharedstrings.xml'];
    if (sst != null) {
      for (final si in _all(_xml(sst), 'si')) {
        shared.add(_itemText(si));
      }
    }

    String? keywords;
    final core = files['docprops/core.xml'];
    if (core != null) {
      try {
        final k = _first(_all(XmlDocument.parse(_text(core)), 'keywords'));
        keywords = k?.innerText;
      } catch (_) {
        keywords = null;
      }
    }
    return XlsxWorkbook._(files, sheets, styles, shared, keywords);
  }

  /// "B20" -> (row 20, column 2); null when it is not a cell reference.
  static List<int>? _parseRef(String ref) {
    final m = RegExp(r'^\$?([A-Za-z]{1,3})\$?(\d+)$').firstMatch(ref.trim());
    if (m == null) return null;
    var col = 0;
    for (final c in m.group(1)!.toUpperCase().codeUnits) {
      col = col * 26 + (c - 64);
    }
    final row = int.parse(m.group(2)!);
    return [row, col];
  }

  static XlsxRange? _parseRange(String ref) {
    final parts = ref.split(':');
    final a = _parseRef(parts.first);
    final b = _parseRef(parts.length > 1 ? parts[1] : parts.first);
    if (a == null || b == null) return null;
    return XlsxRange(
      a[0] < b[0] ? a[0] : b[0],
      a[1] < b[1] ? a[1] : b[1],
      a[0] > b[0] ? a[0] : b[0],
      a[1] > b[1] ? a[1] : b[1],
    );
  }

  /// Reads sheet number [index] (0-based).
  XlsxSheetData sheet(int index) {
    final info = _sheets[index];
    final file = _files[info.path.toLowerCase()];
    if (file == null) {
      throw XlsxFormatException(XlsxProblem.corrupt, 'missing ${info.path}');
    }
    final doc = _xml(file);
    final cells = <int, XlsxCell>{};

    final sheetData = _first(_all(doc, 'sheetData'));
    var rowNo = 0;
    if (sheetData != null) {
      for (final row in _kids(sheetData, 'row')) {
        rowNo = int.tryParse(row.getAttribute('r') ?? '') ?? rowNo + 1;
        var colNo = 0;
        for (final c in _kids(row, 'c')) {
          var r = rowNo;
          final pos = _parseRef(c.getAttribute('r') ?? '');
          if (pos != null) {
            r = pos[0];
            colNo = pos[1];
          } else {
            colNo += 1; // a cell without a reference follows the previous one
          }
          final cell = _readCell(c, r, colNo);
          if (cell != null) cells[XlsxSheetData.key(r, colNo)] = cell;
        }
      }
    }

    final merges = <XlsxRange>[];
    for (final m in _all(doc, 'mergeCell')) {
      final range = _parseRange(m.getAttribute('ref') ?? '');
      if (range != null) merges.add(range);
    }
    return XlsxSheetData(info.name, cells, merges);
  }

  XlsxCell? _readCell(XmlElement c, int row, int col) {
    final type = c.getAttribute('t') ?? 'n';
    final style = int.tryParse(c.getAttribute('s') ?? '') ?? 0;
    final v = _first(_kids(c, 'v'))?.innerText ?? '';

    switch (type) {
      case 's':
        final i = int.tryParse(v.trim());
        final text = (i != null && i >= 0 && i < _shared.length) ? _shared[i] : '';
        return XlsxCell(row, col, XlsxCellKind.text, text, style);
      case 'inlineStr':
        final item = _first(_kids(c, 'is'));
        return XlsxCell(row, col, XlsxCellKind.text,
            item == null ? '' : _itemText(item), style);
      case 'str':
        return XlsxCell(row, col, XlsxCellKind.text, _unescape(v), style);
      case 'b':
        return XlsxCell(row, col, XlsxCellKind.boolean, v, style);
      case 'e':
        return XlsxCell(row, col, XlsxCellKind.error, v, style);
      case 'd':
        return XlsxCell(row, col, XlsxCellKind.dateTime, v, style);
      default:
        if (v.trim().isEmpty) {
          // An empty cell still matters: its style may carry a fill color.
          return XlsxCell(row, col, XlsxCellKind.text, '', style);
        }
        if (styles.isDateTime(style)) {
          return XlsxCell(row, col, XlsxCellKind.dateTime, v, style);
        }
        final plain = RegExp(r'^(-?\d+)\.0+$').firstMatch(v.trim());
        return XlsxCell(row, col, XlsxCellKind.number,
            plain == null ? v.trim() : plain.group(1)!, style);
    }
  }
}
