import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A minimal, dependency-light .xlsx (Office Open XML) writer: one worksheet,
/// inline strings, solid fills, borders, merges and a frozen header. Pure
/// Dart, so it behaves identically on Android, iOS, Windows and Linux.
///
/// Colors are ARGB ints (0xFFRRGGBB), the same representation the app stores.

/// One border edge.
class XlsxEdge {
  const XlsxEdge(this.style, this.argb);

  /// 'thin' or 'medium'.
  final String style;
  final int argb;

  String get key => '$style:$argb';
}

/// The look of a cell. Equal looks share one entry in the file's style table.
class XlsxStyle {
  const XlsxStyle({
    this.bold = false,
    this.italic = false,
    this.fontSize = 11,
    this.fontArgb = 0xFF000000,
    this.fillArgb,
    this.horizontal = 'center',
    this.vertical = 'center',
    this.wrap = false,
    this.shrink = false,
    this.textFormat = false,
    this.rtl = false,
    this.left,
    this.right,
    this.top,
    this.bottom,
  });

  final bool bold;
  final bool italic;
  final double fontSize;
  final int fontArgb;

  /// Solid background color; null = no fill.
  final int? fillArgb;

  /// 'left', 'center', 'right' or 'general'.
  final String horizontal;

  /// 'top', 'center' or 'bottom'.
  final String vertical;

  /// Wrap long text. Excel cannot wrap and shrink at once; wrap wins.
  final bool wrap;
  final bool shrink;

  /// Number format "@": typed values stay text (so "08:00-10:20" is never
  /// turned into a date or a time).
  final bool textFormat;

  /// Right-to-left reading order (Arabic text). Alignment alone does not set
  /// the text direction, so sentences would otherwise be laid out left-to-right.
  final bool rtl;

  final XlsxEdge? left;
  final XlsxEdge? right;
  final XlsxEdge? top;
  final XlsxEdge? bottom;
}

class XlsxCell {
  const XlsxCell({this.text, required this.style});

  /// Null = an empty, styled cell.
  final String? text;
  final XlsxStyle style;
}

/// The single worksheet. Rows and columns are 1-based.
class XlsxSheet {
  XlsxSheet(this.name);

  final String name;
  final Map<int, Map<int, XlsxCell>> _cells = {};
  final Map<int, double> rowHeights = {};
  final Map<int, double> colWidths = {};

  /// Ranges such as "A1:H1".
  final List<String> merges = [];

  /// Rows / columns kept in view while scrolling (0 = none).
  int freezeRows = 0;
  int freezeCols = 0;

  bool showGridLines = true;

  /// Print on one page.
  bool fitToPage = false;

  void put(int row, int col, XlsxCell cell) {
    (_cells[row] ??= <int, XlsxCell>{})[col] = cell;
  }

  XlsxCell? cellAt(int row, int col) => _cells[row]?[col];

  Iterable<int> get usedRows => {..._cells.keys, ...rowHeights.keys};

  int get maxCol {
    var m = 1;
    for (final r in _cells.values) {
      for (final c in r.keys) {
        if (c > m) m = c;
      }
    }
    for (final c in colWidths.keys) {
      if (c > m) m = c;
    }
    return m;
  }
}

class XlsxProperties {
  const XlsxProperties({
    required this.title,
    required this.created,
    this.creator = 'FOCUS',
    this.keywords = '',
  });

  final String title;
  final DateTime created;
  final String creator;
  final String keywords;
}

// ------------------------------------------------------------------ helpers

String _num(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

String _argb(int v) =>
    (v & 0xFFFFFFFF).toRadixString(16).toUpperCase().padLeft(8, '0');

/// Removes characters XML 1.0 cannot carry, then escapes the rest.
String _xml(String s) {
  final b = StringBuffer();
  for (final r in s.replaceAll('\r', '').runes) {
    final ok = r == 0x9 ||
        r == 0xA ||
        (r >= 0x20 && r <= 0xD7FF) ||
        (r >= 0xE000 && r <= 0xFFFD) ||
        (r >= 0x10000 && r <= 0x10FFFF);
    if (!ok) continue;
    switch (r) {
      case 0x26:
        b.write('&amp;');
      case 0x3C:
        b.write('&lt;');
      case 0x3E:
        b.write('&gt;');
      case 0x22:
        b.write('&quot;');
      case 0x27:
        b.write('&apos;');
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString();
}

String _sheetName(String raw) {
  var n = raw.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
  if (n.startsWith("'")) n = n.substring(1);
  if (n.endsWith("'")) n = n.substring(0, n.length - 1);
  if (n.length > 31) n = n.substring(0, 31).trim();
  return n.isEmpty ? 'Sheet1' : n;
}

String _w3cDate(DateTime d) => '${d.toUtc().toIso8601String().split('.').first}Z';

// ------------------------------------------------------------- style table

class _StyleTable {
  _StyleTable() {
    // Index 0 of each list is what Excel treats as the default.
    _fontIx[_fontXml(const XlsxStyle())] = 0;
    fonts.add(_fontXml(const XlsxStyle()));
    fills
      ..add('<fill><patternFill patternType="none"/></fill>')
      ..add('<fill><patternFill patternType="gray125"/></fill>');
    final emptyBorder = _borderXml(const XlsxStyle());
    _borderIx[emptyBorder] = 0;
    borders.add(emptyBorder);
    const base = '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>';
    _xfIx[base] = 0;
    xfs.add(base);
  }

  final List<String> fonts = [];
  final List<String> fills = [];
  final List<String> borders = [];
  final List<String> xfs = [];
  final Map<String, int> _fontIx = {};
  final Map<int, int> _fillIx = {};
  final Map<String, int> _borderIx = {};
  final Map<String, int> _xfIx = {};

  static String _fontXml(XlsxStyle s) => '<font>'
      '${s.bold ? '<b/>' : ''}'
      '${s.italic ? '<i/>' : ''}'
      '<sz val="${_num(s.fontSize)}"/>'
      '<color rgb="${_argb(s.fontArgb)}"/>'
      '<name val="Calibri"/><family val="2"/></font>';

  static String _edge(String tag, XlsxEdge? e) => e == null
      ? '<$tag/>'
      : '<$tag style="${e.style}"><color rgb="${_argb(e.argb)}"/></$tag>';

  static String _borderXml(XlsxStyle s) => '<border>'
      '${_edge('left', s.left)}${_edge('right', s.right)}'
      '${_edge('top', s.top)}${_edge('bottom', s.bottom)}'
      '<diagonal/></border>';

  int _font(XlsxStyle s) {
    final x = _fontXml(s);
    return _fontIx.putIfAbsent(x, () {
      fonts.add(x);
      return fonts.length - 1;
    });
  }

  int _fill(int? argb) {
    if (argb == null) return 0;
    final key = argb & 0xFFFFFFFF;
    return _fillIx.putIfAbsent(key, () {
      fills.add('<fill><patternFill patternType="solid">'
          '<fgColor rgb="${_argb(key)}"/><bgColor indexed="64"/>'
          '</patternFill></fill>');
      return fills.length - 1;
    });
  }

  int _border(XlsxStyle s) {
    final x = _borderXml(s);
    return _borderIx.putIfAbsent(x, () {
      borders.add(x);
      return borders.length - 1;
    });
  }

  /// Index of the cell format (xf) for [s], creating it on first use.
  int xf(XlsxStyle s) {
    final wrap = s.wrap;
    final shrink = s.shrink && !wrap;
    final x = '<xf numFmtId="${s.textFormat ? 49 : 0}" fontId="${_font(s)}" '
        'fillId="${_fill(s.fillArgb)}" borderId="${_border(s)}" xfId="0" '
        'applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" '
        'applyAlignment="1"><alignment horizontal="${s.horizontal}" '
        'vertical="${s.vertical}"${wrap ? ' wrapText="1"' : ''}'
        '${shrink ? ' shrinkToFit="1"' : ''}'
        '${s.rtl ? ' readingOrder="2"' : ''}/></xf>';
    return _xfIx.putIfAbsent(x, () {
      xfs.add(x);
      return xfs.length - 1;
    });
  }

  String toXml() => '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="${fonts.length}">${fonts.join()}</fonts>'
      '<fills count="${fills.length}">${fills.join()}</fills>'
      '<borders count="${borders.length}">${borders.join()}</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="${xfs.length}">${xfs.join()}</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';
}

// ------------------------------------------------------------------- parts

const String _nsMain = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const String _nsRel =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const String _xmlHead = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

String _colName(int col) {
  var n = col;
  final chars = <String>[];
  while (n > 0) {
    chars.add(String.fromCharCode(65 + (n - 1) % 26));
    n = (n - 1) ~/ 26;
  }
  return chars.reversed.join();
}

String _sheetXml(XlsxSheet sheet, _StyleTable styles) {
  final rows = sheet.usedRows.toList()..sort();
  final lastRow = rows.isEmpty ? 1 : rows.last;
  final lastCol = sheet.maxCol;

  final view = StringBuffer('<sheetView tabSelected="1"');
  if (!sheet.showGridLines) view.write(' showGridLines="0"');
  view.write(' workbookViewId="0">');
  if (sheet.freezeRows > 0 || sheet.freezeCols > 0) {
    final pane = sheet.freezeRows > 0 && sheet.freezeCols > 0
        ? 'bottomRight'
        : (sheet.freezeRows > 0 ? 'bottomLeft' : 'topRight');
    final topLeft = '${_colName(sheet.freezeCols + 1)}${sheet.freezeRows + 1}';
    view.write('<pane');
    if (sheet.freezeCols > 0) view.write(' xSplit="${sheet.freezeCols}"');
    if (sheet.freezeRows > 0) view.write(' ySplit="${sheet.freezeRows}"');
    view.write(' topLeftCell="$topLeft" activePane="$pane" state="frozen"/>');
    view.write('<selection pane="$pane" activeCell="$topLeft" sqref="$topLeft"/>');
  }
  view.write('</sheetView>');

  final cols = StringBuffer();
  final colKeys = sheet.colWidths.keys.toList()..sort();
  for (final c in colKeys) {
    cols.write('<col min="$c" max="$c" width="${_num(sheet.colWidths[c]!)}" '
        'customWidth="1"/>');
  }

  final data = StringBuffer();
  for (final r in rows) {
    final h = sheet.rowHeights[r];
    data.write('<row r="$r"');
    if (h != null) data.write(' ht="${_num(h)}" customHeight="1"');
    data.write('>');
    final cells = sheet._cells[r];
    if (cells != null) {
      final cs = cells.keys.toList()..sort();
      for (final c in cs) {
        final cell = cells[c]!;
        final ref = '${_colName(c)}$r';
        final s = styles.xf(cell.style);
        final text = cell.text;
        if (text == null) {
          data.write('<c r="$ref" s="$s"/>');
        } else {
          data.write('<c r="$ref" s="$s" t="inlineStr"><is>'
              '<t xml:space="preserve">${_xml(text)}</t></is></c>');
        }
      }
    }
    data.write('</row>');
  }

  final merges = sheet.merges.isEmpty
      ? ''
      : '<mergeCells count="${sheet.merges.length}">'
          '${sheet.merges.map((m) => '<mergeCell ref="$m"/>').join()}'
          '</mergeCells>';

  return '$_xmlHead<worksheet xmlns="$_nsMain" xmlns:r="$_nsRel">'
      '${sheet.fitToPage ? '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>' : ''}'
      '<dimension ref="A1:${_colName(lastCol)}$lastRow"/>'
      '<sheetViews>$view</sheetViews>'
      '<sheetFormatPr defaultRowHeight="15"/>'
      '${colKeys.isEmpty ? '' : '<cols>$cols</cols>'}'
      '<sheetData>$data</sheetData>'
      '$merges'
      '<pageMargins left="0.5" right="0.5" top="0.5" bottom="0.5" header="0.3" footer="0.3"/>'
      '${sheet.fitToPage ? '<pageSetup orientation="portrait" fitToWidth="1" fitToHeight="1"/>' : ''}'
      '</worksheet>';
}

String _corePropsXml(XlsxProperties p) => '$_xmlHead'
    '<cp:coreProperties '
    'xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
    'xmlns:dc="http://purl.org/dc/elements/1.1/" '
    'xmlns:dcterms="http://purl.org/dc/terms/" '
    'xmlns:dcmitype="http://purl.org/dc/dcmitype/" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
    '<dc:title>${_xml(p.title)}</dc:title>'
    '<dc:creator>${_xml(p.creator)}</dc:creator>'
    '<cp:keywords>${_xml(p.keywords)}</cp:keywords>'
    '<dcterms:created xsi:type="dcterms:W3CDTF">${_w3cDate(p.created)}</dcterms:created>'
    '<dcterms:modified xsi:type="dcterms:W3CDTF">${_w3cDate(p.created)}</dcterms:modified>'
    '</cp:coreProperties>';

const String _contentTypes = '$_xmlHead'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
    '</Types>';

const String _rootRels = '$_xmlHead'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
    '</Relationships>';

const String _workbookRels = '$_xmlHead'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
    '</Relationships>';

/// Builds the complete .xlsx file.
Uint8List buildXlsx(XlsxSheet sheet, XlsxProperties props) {
  final styles = _StyleTable();
  // The sheet must be rendered first: it registers every style it uses.
  final sheetXml = _sheetXml(sheet, styles);

  final workbook = '$_xmlHead<workbook xmlns="$_nsMain" xmlns:r="$_nsRel">'
      '<bookViews><workbookView xWindow="0" yWindow="0" windowWidth="24000" windowHeight="12000"/></bookViews>'
      '<sheets><sheet name="${_xml(_sheetName(sheet.name))}" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';

  final archive = Archive();
  void add(String path, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  add('[Content_Types].xml', _contentTypes);
  add('_rels/.rels', _rootRels);
  add('xl/workbook.xml', workbook);
  add('xl/_rels/workbook.xml.rels', _workbookRels);
  add('xl/styles.xml', styles.toXml());
  add('xl/worksheets/sheet1.xml', sheetXml);
  add('docProps/core.xml', _corePropsXml(props));

  final out = ZipEncoder().encode(archive);
  if (out == null) throw StateError('Could not create the Excel file.');
  return Uint8List.fromList(out);
}
