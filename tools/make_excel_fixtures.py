#!/usr/bin/env python3
"""Builds the Excel import fixtures in test/fixtures/excel/.

Each fixture is made with openpyxl (which, like Excel, writes RGB colors with
alpha 00 and theme colors with tints) or by hand-written XML, and ships with a
`<name>.expected.json` recording what was put in. Colors written as theme or
indexed colors get their expected RGB from LibreOffice's own resolution of the
same file (the independent ground truth), not from this repo's parser.

    python3 tools/make_excel_fixtures.py        (needs openpyxl; LibreOffice
                                                 `soffice` for the ground truth)

The generated files are committed, so CI needs neither.
"""
import io
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import openpyxl
from openpyxl.styles import Alignment, Font, GradientFill, PatternFill
from openpyxl.styles.colors import Color

OUT = Path(__file__).resolve().parent.parent / "test" / "fixtures" / "excel"

NAMES = {
    "en": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"],
    "ar": ["الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"],
}
EN_DASH = "\u2013"


def fmt(m):
    return f"{m // 60:02d}:{m % 60:02d}"


def label(i):
    return f"{fmt(i * 30)}{EN_DASH}{fmt((i + 1) * 30)}"


def week_order(lang):
    start = 6 if lang == "ar" else 1
    return [(start - 1 + i) % 7 + 1 for i in range(7)]


def marker(lang):
    return "FOCUS-TIMETABLE-V1 days=" + "".join(map(str, week_order(lang))) + " slot=30"


def new_template(lang="en"):
    """An empty timetable laid out like the app's template (built independently)."""
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "Timetable"
    ws["A1"] = "Weekly timetable"
    ws.merge_cells("A1:H1")
    ws["A3"] = "Time"
    for i, wd in enumerate(week_order(lang)):
        ws.cell(3, 2 + i, NAMES[lang][wd - 1])
    for i in range(48):
        r = 4 + i
        c = ws.cell(r, 1, label(i))
        full = i % 2 == 0
        c.fill = PatternFill("solid", fgColor=Color(rgb="FFB4C7E7" if full else "FFE7EEF8"))
        c.font = Font(bold=full)
        ws.row_dimensions[r].height = 17
        for col in range(2, 9):
            ws.cell(r, col).number_format = "@"
    ws.freeze_panes = "B4"
    wb.properties.keywords = marker(lang)
    return wb


def rgb_fill(rgb, alpha="FF"):
    return PatternFill("solid", fgColor=Color(rgb=alpha + rgb))


def put(ws, ref, text, fill=None):
    """Write text and color into a cell or a merged range, the way Excel does:
    the value in the top-left cell, the fill on every cell of the range."""
    if ":" in ref:
        ws.merge_cells(ref)
        cells = [c for row in ws[ref] for c in row]
        first = cells[0]
    else:
        cells = [ws[ref]]
        first = cells[0]
    first.value = text
    first.alignment = Alignment(wrap_text=True, vertical="center", horizontal="center")
    if fill is not None:
        for c in cells:
            c.fill = fill


class Expect:
    def __init__(self, lang="en"):
        self.order = week_order(lang)
        self.activities = []
        self.issues = []

    def act(self, title, col, start, end, color=None, explicit=False, cell=None):
        self.activities.append({
            "title": title, "weekday": self.order[col - 2],
            "start": start, "end": end, "color": color, "explicit": explicit,
            **({"cell": cell} if cell else {}),
        })

    def issue(self, code, cell=None):
        d = {"code": code}
        if cell:
            d["cell"] = cell
        self.issues.append(d)

    def save(self, name, description, **extra):
        data = {"description": description, "activities": self.activities, "issues": self.issues, **extra}
        (OUT / f"{name}.expected.json").write_text(
            json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")


def m(hhmm):
    h, mi = hhmm.split(":")
    return int(h) * 60 + int(mi)


def argb(rgb):
    return int("FF" + rgb, 16)


def soffice_resave(src: Path):
    """LibreOffice opens and re-saves the file: it writes every color as RGB."""
    if not shutil.which("soffice"):
        sys.exit("soffice is needed to compute the ground truth colors")
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(
            ["soffice", "--headless", "--convert-to", "xlsx:Calc MS Excel 2007 XML",
             "--outdir", d, str(src)],
            check=True, capture_output=True, timeout=180)
        return (Path(d) / src.name).read_bytes()


def lo_html_colors(src: Path):
    """title -> 'RRGGBB' as LibreOffice itself paints each cell. Its HTML export
    writes the resolved color of theme / tinted / indexed fills, so this is an
    answer that does not come from this repo's code. (Its xlsx export keeps
    theme references, which would prove nothing.)"""
    import html as htmllib
    if not shutil.which("soffice"):
        sys.exit("soffice is needed to compute the ground truth colors")
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["soffice", "--headless", "--convert-to", "html", "--outdir", d, str(src)],
                       check=True, capture_output=True, timeout=180)
        page = (Path(d) / (src.stem + ".html")).read_text(encoding="utf-8", errors="replace")
    found = {}
    for attrs, inner in re.findall(r"<td([^>]*)>(.*?)</td>", page, re.S):
        text = htmllib.unescape(re.sub(r"<[^>]+>", "", inner)).strip()
        bg = re.search(r'bgcolor="#([0-9A-Fa-f]{6})"', attrs)
        if re.fullmatch(r"[ti]\d+(_\d+)?", text):
            assert bg, f"no color for {text}"
            found[text] = bg.group(1).upper()
    return found


def color_or_none(hex6):
    """White means 'no custom color' (the app's automatic color)."""
    return None if hex6 == "FFFFFF" else int("FF" + hex6, 16)


# ------------------------------------------------------------------ fixtures

def basic_en():
    wb = new_template("en")
    ws = wb.active
    e = Expect("en")
    MON, TUE, WED, THU = 2, 3, 4, 5
    # Monday: merged blocks; position gives the time. alpha-00 and alpha-FF colors.
    put(ws, "B20:B23", "Mathematics", rgb_fill("FFC000", "00"))
    e.act("Mathematics", MON, m("08:00"), m("10:00"), argb("FFC000"), cell="B20:B23")
    put(ws, "B24:B26", "Physics", rgb_fill("A9D08E", "00"))
    e.act("Physics", MON, m("10:00"), m("11:30"), argb("A9D08E"), cell="B24:B26")
    put(ws, "B32:B33", "Programming", rgb_fill("9DC3E6", "FF"))
    e.act("Programming", MON, m("14:00"), m("15:00"), argb("9DC3E6"), cell="B32:B33")
    # Tuesday: written times override the cell position and merge boundaries.
    put(ws, "C20:C24", "Mathematics: 08:00" + EN_DASH + "10:20", rgb_fill("FFC000"))
    e.act("Mathematics", TUE, m("08:00"), m("10:20"), argb("FFC000"), True, "C20:C24")
    put(ws, "C26", "Physics 10:25 " + EN_DASH + " 11:30", rgb_fill("F4B183"))
    e.act("Physics", TUE, m("10:25"), m("11:30"), argb("F4B183"), True, "C26")
    put(ws, "C28", "Chemistry 13:00 to 14:15", rgb_fill("C9C9C9"))
    e.act("Chemistry", TUE, m("13:00"), m("14:15"), argb("C9C9C9"), True, "C28")
    # Wednesday: two activities inside one half hour, each in its own cell/color.
    put(ws, "D20", "Maths 08:00-08:20", rgb_fill("FF0000"))
    e.act("Maths", WED, m("08:00"), m("08:20"), argb("FF0000"), True, "D20")
    put(ws, "D19", "Reading 08:20-08:30", rgb_fill("0000FF"))      # free cell above
    e.act("Reading", WED, m("08:20"), m("08:30"), argb("0000FF"), True, "D19")
    # Title on one line, range on the next.
    put(ws, "D40:D43", "Yoga\n18:00" + EN_DASH + "19:30", rgb_fill("E2EFDA"))
    e.act("Yoga", WED, m("18:00"), m("19:30"), argb("E2EFDA"), True, "D40:D43")
    # Two activities in the same cell: they share that cell's one color.
    put(ws, "D44", "Reading 20:00" + EN_DASH + "20:20\nWriting 20:20" + EN_DASH + "20:30",
        rgb_fill("FFE699"))
    e.act("Reading", WED, m("20:00"), m("20:20"), argb("FFE699"), True, "D44")
    e.act("Writing", WED, m("20:20"), m("20:30"), argb("FFE699"), True, "D44")
    # Thursday: first and last rows (24:00 end), no color, and a white fill = no color.
    put(ws, "E4:E5", "Night shift")
    e.act("Night shift", THU, 0, 60, None, cell="E4:E5")
    put(ws, "E50:E51", "Late study", rgb_fill("D9D2E9"))
    e.act("Late study", THU, m("23:00"), 1440, argb("D9D2E9"), cell="E50:E51")
    put(ws, "E10", "Whitebox", rgb_fill("FFFFFF"))
    e.act("Whitebox", THU, m("03:00"), m("03:30"), None, cell="E10")
    wb.save(OUT / "basic_en.xlsx")
    e.save("basic_en", "merged blocks, written times, same-half-hour activities, colors, edges")
    # The same content after LibreOffice re-saved it (shared strings, resolved colors).
    (OUT / "basic_en_lo.xlsx").write_bytes(soffice_resave(OUT / "basic_en.xlsx"))
    e.save("basic_en_lo", "basic_en after a LibreOffice re-save: same activities and colors")


def arabic_saturday():
    wb = new_template("ar")
    ws = wb.active
    e = Expect("ar")
    put(ws, "B20:B23", "\u0631\u064a\u0627\u0636\u064a\u0627\u062a", rgb_fill("FFC000"))   # column B = Saturday
    e.act("\u0631\u064a\u0627\u0636\u064a\u0627\u062a", 2, m("08:00"), m("10:00"), argb("FFC000"), cell="B20:B23")
    put(ws, "H23", "Friday 09:30" + EN_DASH + "10:00", rgb_fill("A9D08E"))                  # column H = Friday; row 23 = 09:30
    e.act("Friday", 8, m("09:30"), m("10:00"), argb("A9D08E"), True, "H23")
    put(ws, "D26", "\u200e\u0646\u0634\u0627\u0637 \u200e11:00\u200e" + EN_DASH + "\u200e11:45", rgb_fill("9DC3E6"))  # Monday; row 26 = 11:00; LRM marks
    e.act("\u0646\u0634\u0627\u0637", 4, m("11:00"), m("11:45"), argb("9DC3E6"), True, "D26")
    wb.save(OUT / "arabic_saturday.xlsx")
    e.save("arabic_saturday", "Arabic template: Saturday first, direction marks around times")


def empty_template():
    new_template("en").save(OUT / "empty_template.xlsx")
    e = Expect("en")
    e.issue("noActivities")
    e.save("empty_template", "an untouched template has no activities")


THEME_TINTS = [None, -0.249977111117893, -0.499984740745262,
               0.399975585192419, 0.599993896298105, 0.799979614258413]
THEME_2013 = {"dk2": "44546A", "lt2": "E7E6E6", "accent1": "4472C4", "accent2": "ED7D31",
              "accent3": "A5A5A5", "accent4": "FFC000", "accent5": "5B9BD5", "accent6": "70AD47"}


def patch_theme_2013(path: Path):
    """Replace the theme colors with the Office 2013+ palette (proves the parser
    reads the theme from the file instead of assuming one)."""
    src = zipfile.ZipFile(path)
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for item in src.namelist():
            data = src.read(item)
            if item == "xl/theme/theme1.xml":
                x = data.decode("utf-8")
                for name, val in THEME_2013.items():
                    x, n = re.subn(rf'(<a:{name}>\s*<a:srgbClr val=")[0-9A-Fa-f]{{6}}(")', rf"\g<1>{val}\g<2>", x)
                    assert n == 1, name
                data = x.encode("utf-8")
            z.writestr(item, data)
    path.write_bytes(buf.getvalue())


def theme_tint(name, patch=False):
    wb = new_template("en")
    ws = wb.active
    cells = []
    k = 0
    for theme in range(10):
        for t_i, tint in enumerate(THEME_TINTS):
            r, col = 4 + k // 7, 2 + k % 7
            ref = ws.cell(r, col).coordinate
            kwargs = {"theme": theme}
            if tint is not None:
                kwargs["tint"] = tint
            put(ws, ref, f"t{theme}_{t_i}", PatternFill("solid", fgColor=Color(**kwargs)))
            cells.append((ref, f"t{theme}_{t_i}", r, col))
            k += 1
    path = OUT / f"{name}.xlsx"
    wb.save(path)
    if patch:
        patch_theme_2013(path)
    truth = lo_html_colors(path)
    assert len(truth) == len(cells), (len(truth), len(cells))
    e = Expect("en")
    for ref, title, r, col in cells:
        start = (r - 4) * 30
        e.act(title, col, start, start + 30, color_or_none(truth[title]), cell=ref)
    e.save(name, "theme colors with tints; expected RGB = LibreOffice's own resolution")


def indexed():
    wb = new_template("en")
    ws = wb.active
    cells = []
    for k, idx in enumerate(range(8, 64)):
        r, col = 4 + k // 7, 2 + k % 7
        ref = ws.cell(r, col).coordinate
        put(ws, ref, f"i{idx}", PatternFill("solid", fgColor=Color(indexed=idx)))
        cells.append((ref, f"i{idx}", r, col))
    path = OUT / "indexed.xlsx"
    wb.save(path)
    truth = lo_html_colors(path)
    assert len(truth) == len(cells), (len(truth), len(cells))
    e = Expect("en")
    for ref, title, r, col in cells:
        start = (r - 4) * 30
        e.act(title, col, start, start + 30, color_or_none(truth[title]), cell=ref)
    e.save("indexed", "indexed palette colors; expected RGB = LibreOffice's resolution")


def invalid_times():
    wb = new_template("en")
    ws = wb.active
    e = Expect("en")
    bad = [
        ("B4", "A 25:00" + EN_DASH + "26:00"),
        ("B5", "B 10:20" + EN_DASH + "08:00"),
        ("B6", "C 22:00" + EN_DASH + "02:00"),
        ("B7", "D 08:00" + EN_DASH + "08:00"),
        ("B8", "E 24:00" + EN_DASH + "24:30"),
        ("B9", "F 23:30" + EN_DASH + "24:30"),
        ("B10", "G 12:75" + EN_DASH + "13:00"),
    ]
    for ref, text in bad:
        put(ws, ref, text, rgb_fill("FFC000"))
        e.issue("invalidTime", ref)
    put(ws, "B12", "Gym at 18:00", rgb_fill("92D050"))       # a lone time, no range
    e.act("Gym at 18:00", 2, m("04:00"), m("04:30"), argb("92D050"), cell="B12")      # row 12 = 04:00
    e.issue("timeWithoutRange", "B12")
    put(ws, "B22", "Valid 09:00" + EN_DASH + "09:45")                       # row 22 = 09:00
    e.act("Valid", 2, m("09:00"), m("09:45"), None, True, "B22")
    # A written time more than 2 hours away from its cell is imported but reported
    # (probably a typo). A nearby one is not: that is how a second activity is put
    # in the nearest free cell (see Reading 08:20-08:30 in basic_en).
    put(ws, "B16", "Misplaced 20:00" + EN_DASH + "21:00")
    e.act("Misplaced", 2, m("20:00"), m("21:00"), None, True, "B16")
    e.issue("timeOutsideCell", "B16")
    wb.save(OUT / "invalid_times.xlsx")
    e.save("invalid_times", "bad clock values, reversed/zero/midnight-crossing ranges, lone time")


def unsupported_fill():
    wb = new_template("en")
    ws = wb.active
    e = Expect("en")
    put(ws, "B4", "Pattern", PatternFill("darkGray", fgColor=Color(rgb="FFFF0000"), bgColor=Color(rgb="FFFFFFFF")))
    e.act("Pattern", 2, 0, 30, None, cell="B4")
    e.issue("unsupportedFill", "B4")
    put(ws, "B5", "Gradient", GradientFill(stop=("FF0000", "0000FF")))
    e.act("Gradient", 2, 30, 60, None, cell="B5")
    e.issue("unsupportedFill", "B5")
    put(ws, "B6", "Plain", rgb_fill("92D050"))
    e.act("Plain", 2, 60, 90, argb("92D050"), cell="B6")
    wb.save(OUT / "unsupported_fill.xlsx")
    e.save("unsupported_fill", "pattern and gradient fills: imported without color, reported")


def merges_edge():
    wb = new_template("en")
    ws = wb.active
    e = Expect("en")
    put(ws, "B20:C21", "Team meeting", rgb_fill("F8CBAD"))              # across two days
    e.act("Team meeting", 2, m("08:00"), m("09:00"), argb("F8CBAD"), cell="B20:C21")
    e.act("Team meeting", 3, m("08:00"), m("09:00"), argb("F8CBAD"), cell="B20:C21")
    e.issue("mergeAcrossDays", "B20:C21")
    put(ws, "G50:G52", "Overnight", rgb_fill("B4A7D6"))                 # runs past the last row
    e.act("Overnight", 7, m("23:00"), 1440, argb("B4A7D6"), cell="G50:G52")
    e.issue("mergeExtendsOutsideGrid", "G50:G52")
    ws.merge_cells("A30:B30")                                           # touches the time column
    e.issue("mergeIncludesTimeColumn", "A30:B30")
    ws["D40"].fill = rgb_fill("FF0000")                                 # colored but nameless
    e.issue("missingName", "D40")
    put(ws, "E40", "09:00" + EN_DASH + "10:00", rgb_fill("00B0F0"))     # only a time
    e.issue("missingName", "E40")
    wb.save(OUT / "merges_edge.xlsx")
    e.save("merges_edge", "merge across days / past the grid / into the time column; nameless cells")


def fallback_marker():
    wb = new_template("ar")
    ws = wb.active
    for i in range(7):
        ws.cell(3, 2 + i, f"col{i + 1}")                                # headers unreadable
    e = Expect("ar")
    put(ws, "B20", "First column", rgb_fill("FFC000"))                  # Saturday per the marker
    e.act("First column", 2, m("08:00"), m("08:30"), argb("FFC000"), cell="B20")
    put(ws, "H20", "Last column", rgb_fill("70AD47"))                   # Friday
    e.act("Last column", 8, m("08:00"), m("08:30"), argb("70AD47"), cell="H20")
    e.issue("headersFromMarker")
    wb.save(OUT / "fallback_marker.xlsx")
    e.save("fallback_marker", "weekday headers unreadable: column order recovered from the file marker")


# ---- hand-written XML: shapes real generators produce that openpyxl will not

def raw_xlsx(sheet_rows_xml, shared_strings_xml=None, merges=(), keywords=None, styles_extra=""):
    """A tiny hand-built workbook. Style 1 = no fill, 2 = solid FFC6E0B4, 3 = date format."""
    ns = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    styles = (
        f'<?xml version="1.0" encoding="UTF-8"?><styleSheet xmlns="{ns}">'
        '<numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy\\-mm\\-dd"/></numFmts>'
        '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FFC6E0B4"/><bgColor indexed="64"/></patternFill></fill></fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="0" fillId="2" borderId="0" xfId="0" applyFill="1"/>'
        '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>'
        f'{styles_extra}</styleSheet>')
    labels = "".join(
        f'<row r="{4 + i}"><c r="A{4 + i}" t="inlineStr"><is><t>{label(i)}</t></is></c>__ROW{4 + i}__</row>'
        for i in range(48))
    for r, xml in sheet_rows_xml.items():
        labels = labels.replace(f"__ROW{r}__", xml)
    labels = re.sub(r"__ROW\d+__", "", labels)
    head = ('<row r="3"><c r="A3" t="inlineStr"><is><t>Time</t></is></c>' + "".join(
        f'<c r="{chr(66 + i)}3" t="inlineStr"><is><t>{NAMES["en"][i]}</t></is></c>' for i in range(7)) + "</row>")
    merge_xml = (f'<mergeCells count="{len(merges)}">' + "".join(f'<mergeCell ref="{x}"/>' for x in merges) + "</mergeCells>") if merges else ""
    sheet = (f'<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="{ns}"><sheetData>{head}{labels}</sheetData>{merge_xml}</worksheet>')
    wb_xml = (f'<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="{ns}" '
              'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
              '<sheets><sheet name="T" sheetId="1" r:id="rId1"/></sheets></workbook>')
    rels = ('<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="/xl/worksheets/sheet1.xml"/>'
            '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
            + ('<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>' if shared_strings_xml else '')
            + '</Relationships>')
    root_rels = ('<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                 '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
                 + ('<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>' if keywords else '')
                 + '</Relationships>')
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("[Content_Types].xml", '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="xml" ContentType="application/xml"/><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/></Types>')
        z.writestr("_rels/.rels", root_rels)
        z.writestr("xl/workbook.xml", wb_xml)
        z.writestr("xl/_rels/workbook.xml.rels", rels)
        z.writestr("xl/styles.xml", styles)
        z.writestr("xl/worksheets/sheet1.xml", sheet)
        if shared_strings_xml:
            z.writestr("xl/sharedStrings.xml", shared_strings_xml)
        if keywords:
            z.writestr("docProps/core.xml", f'<?xml version="1.0"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"><cp:keywords>{keywords}</cp:keywords></cp:coreProperties>')
    return buf.getvalue()


def strings_raw():
    ns = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    sst = (f'<?xml version="1.0" encoding="UTF-8"?><sst xmlns="{ns}" count="3" uniqueCount="3">'
           '<si><r><rPr><b/></rPr><t xml:space="preserve">Rich </t></r><r><t>text</t></r>'
           '<rPh sb="0" eb="1"><t>IGNORED</t></rPh></si>'
           '<si><t xml:space="preserve">Line one_x000D_\nLine two</t></si>'
           '<si><t>Under_x005F_score</t></si></sst>')
    rows = {
        4: '<c r="B4" s="2" t="inlineStr"><is><t>Inline task</t></is></c>',
        5: '<c r="B5" s="2" t="s"><v>0</v></c>',
        6: '<c r="B6" t="s"><v>1</v></c>',
        7: '<c r="B7"><v>42</v></c>',
        8: '<c r="B8" t="b"><v>1</v></c>',
        9: '<c r="B9" t="e"><v>#REF!</v></c>',
        10: '<c r="B10" s="3"><v>46000</v></c>',
        11: '<c t="inlineStr"><is><t>No ref attribute</t></is></c>',        # B11 by position
        12: '<c r="B12" t="s"><v>2</v></c>',
        13: '<c r="B13" t="str"><v>Formula result</v></c>',
    }
    (OUT / "strings_raw.xlsx").write_bytes(raw_xlsx(rows, sst))
    e = Expect("en")
    e.act("Inline task", 2, 0, 30, argb("C6E0B4"), cell="B4")
    e.act("Rich text", 2, 30, 60, argb("C6E0B4"), cell="B5")
    e.act("Line one Line two", 2, 60, 90, None, cell="B6")
    e.act("42", 2, 90, 120, None, cell="B7")
    e.issue("unreadableCell", "B8")
    e.issue("unreadableCell", "B9")
    e.issue("dateOrTimeCell", "B10")
    e.act("No ref attribute", 2, 210, 240, None, cell="B11")
    e.act("Under_score", 2, 240, 270, None, cell="B12")
    e.act("Formula result", 2, 270, 300, None, cell="B13")
    e.save("strings_raw", "inline strings, rich text, phonetic runs, escapes, cell without r=, odd cell types")


def hidden_in_merge():
    rows = {
        20: '<c r="B20" s="2" t="inlineStr"><is><t>Anchor</t></is></c>',
        21: '<c r="B21" t="inlineStr"><is><t>Hidden text</t></is></c>',
    }
    (OUT / "hidden_in_merge.xlsx").write_bytes(raw_xlsx(rows, merges=["B20:B22"]))
    e = Expect("en")
    e.act("Anchor", 2, m("08:00"), m("09:30"), argb("C6E0B4"), cell="B20:B22")
    e.issue("hiddenTextInMerge", "B21")
    e.save("hidden_in_merge", "text sitting in a cell covered by a merge is reported, not dropped")


def duplicate_rows():
    rows = {20: '<c r="B20" t="inlineStr"><is><t>Only once</t></is></c>'}
    data = raw_xlsx(rows)
    # Break the grid: the label of row 21 repeats row 20's, the label of row 30 is gone.
    z = zipfile.ZipFile(io.BytesIO(data))
    sheet = z.read("xl/worksheets/sheet1.xml").decode()
    sheet = sheet.replace(f"<t>{label(17)}</t>", f"<t>{label(16)}</t>", 1)
    sheet = sheet.replace(f"<t>{label(26)}</t>", "<t>?</t>", 1)
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as o:
        for n in z.namelist():
            o.writestr(n, sheet if n == "xl/worksheets/sheet1.xml" else z.read(n))
    (OUT / "duplicate_rows.xlsx").write_bytes(buf.getvalue())
    e = Expect("en")
    e.act("Only once", 2, m("08:00"), m("08:30"), None, cell="B20")
    e.issue("duplicateTimeRows", "A21")
    e.issue("missingTimeRows")
    e.save("duplicate_rows", "a repeated and a missing time label are reported")


def not_a_timetable():
    wb = openpyxl.Workbook()
    wb.active["A1"] = "Just a sheet"
    wb.save(OUT / "not_a_timetable.xlsx")
    (OUT / "not_a_timetable.expected.json").write_text(
        json.dumps({"description": "a valid xlsx without time rows", "failure": "notATimetable"}), encoding="utf-8")


def broken_files():
    good = (OUT / "basic_en.xlsx").read_bytes()
    (OUT / "truncated.xlsx").write_bytes(good[: len(good) // 3])
    (OUT / "legacy.xls").write_bytes(bytes.fromhex("D0CF11E0A1B11AE1") + b"\x00" * 512)
    (OUT / "notes.csv").write_bytes("Time,Monday\n08:00,Maths\n".encode())
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("mimetype", "application/vnd.oasis.opendocument.spreadsheet")
        z.writestr("content.xml", "<office:document-content/>")
    (OUT / "sheet.ods").write_bytes(buf.getvalue())
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("hello.txt", "not a workbook")
    (OUT / "plain_zip.xlsx").write_bytes(buf.getvalue())
    expected = {"truncated.xlsx": "corruptFile", "legacy.xls": "unsupportedFormat",
                "notes.csv": "notAnXlsx", "sheet.ods": "unsupportedFormat",
                "plain_zip.xlsx": "notAnXlsx"}
    (OUT / "broken_files.expected.json").write_text(json.dumps(expected, indent=1), encoding="utf-8")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for fn in (basic_en, arabic_saturday, empty_template,
               lambda: theme_tint("theme_tint"), lambda: theme_tint("theme_tint_2013", patch=True),
               indexed, invalid_times, unsupported_fill, merges_edge, fallback_marker, strings_raw,
               hidden_in_merge, duplicate_rows, not_a_timetable, broken_files):
        fn()
    print("wrote", len(list(OUT.iterdir())), "files to", OUT)


if __name__ == "__main__":
    main()
