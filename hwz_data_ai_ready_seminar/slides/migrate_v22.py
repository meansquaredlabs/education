"""Add four Block-1 slides on how Snowflake implements the data lifecycle, cataloguing, governance and data-management roles.

Usage: python3 migrate_v22.py <in.pptx> <out.pptx>
Inserted after «Plattform als Fundament», before the blueprint. Layouts are cloned from «Phasen für KI steuern» (table)
and «Plattform als Fundament» (cards); shapes are located by text and position, as in migrate_v21.py.
"""
import copy, re, sys
from pptx import Presentation
from pptx.util import Inches

SRC, DST = sys.argv[1], sys.argv[2]
p = Presentation(SRC)
IN = 914400


def slides():
    return list(p.slides)


def slide_by_kicker(text):
    for s in p.slides:
        for sh in s.shapes:
            if sh.has_text_frame and sh.text_frame.text.strip().upper() == text.upper():
                return s
    raise KeyError(text)


def all_shapes(s):
    out = []
    def walk(shs):
        for sh in shs:
            out.append(sh)
            if sh.shape_type == 6:
                walk(sh.shapes)
    walk(s.shapes)
    return out


def rm(sh):
    sh._element.getparent().remove(sh._element)


def set_paras(sh, texts):
    paras = sh.text_frame.paragraphs
    for i, para in enumerate(paras):
        if i >= len(texts):
            para._p.getparent().remove(para._p)
            continue
        if para.runs:
            para.runs[0].text = texts[i]
            for r in para.runs[1:]:
                r._r.getparent().remove(r._r)
        else:
            para.text = texts[i]
    sh.text_frame.word_wrap = True


def clone_slide(src, index):
    new = p.slides.add_slide(src.slide_layout)
    for el in list(new.shapes._spTree):
        if el.tag.split('}')[1] in ('sp', 'pic', 'grpSp', 'graphicFrame', 'cxnSp'):
            new.shapes._spTree.remove(el)
    for el in src.shapes._spTree:
        if el.tag.split('}')[1] in ('sp', 'pic', 'grpSp', 'graphicFrame', 'cxnSp'):
            new.shapes._spTree.append(copy.deepcopy(el))
    bg = src._element.cSld.bg
    if bg is not None:
        new._element.cSld.insert(0, copy.deepcopy(bg))
    ids = p.slides._sldIdLst
    el = ids[-1]; ids.remove(el); ids.insert(index, el)
    return new


def index_of(s):
    return slides().index(s)


def grid(s, top_min):
    """Text cells of a table-like slide, as rows (sorted by top) of cells (sorted by left)."""
    cells = [sh for sh in s.shapes if sh.has_text_frame and top_min * IN <= sh.top < 6.3 * IN and sh.width < 6 * IN]
    rows = {}
    for c in cells:
        key = next((k for k in rows if abs(k - c.top) < 20000), c.top)
        rows.setdefault(key, []).append(c)
    return [sorted(rows[k], key=lambda x: x.left) for k in sorted(rows)]


def kicker_and_title(s, kicker, title):
    shs = sorted([sh for sh in s.shapes if sh.has_text_frame and sh.top < 1.6 * IN], key=lambda x: x.top)
    set_paras(shs[0], [kicker])
    set_paras(shs[1], [title])


def takeaway(s, text):
    for sh in s.shapes:
        if sh.has_text_frame and sh.top > 6.3 * IN and sh.top < 7 * IN:
            set_paras(sh, [text])
            return
    raise KeyError('takeaway')


def table_slide(after, kicker, title, data, line, notes):
    src = slide_by_kicker('BLOCK 1  ·  PHASEN FÜR KI STEUERN')
    new = clone_slide(src, index_of(after) + 1)
    kicker_and_title(new, kicker, title)
    rows = grid(new, 1.7)
    assert len(rows) == 7 and all(len(r) == 3 for r in rows), [len(r) for r in rows]
    assert len(data) == 7
    for r, vals in zip(rows, data):
        for c, v in zip(r, vals):
            set_paras(c, [v])
    takeaway(new, line)
    new.notes_slide.notes_text_frame.text = notes
    return new


def card_slide(after, kicker, title, cards, notes):
    src = slide_by_kicker('BLOCK 1  ·  PLATTFORM ALS FUNDAMENT')
    new = clone_slide(src, index_of(after) + 1)
    kicker_and_title(new, kicker, title)
    rows = grid(new, 1.6)
    flat = [c for r in rows for c in r]
    labels = sorted([c for c in flat if c.height < 0.6 * IN], key=lambda c: (c.top, c.left))
    bodies = sorted([c for c in flat if c.height >= 0.6 * IN], key=lambda c: (c.top, c.left))
    assert len(labels) == 8 and len(bodies) == 8, (len(labels), len(bodies))
    for sh, (head, body) in zip(zip(labels, bodies), cards):
        set_paras(sh[0], [head])
        set_paras(sh[1], [body])
    new.notes_slide.notes_text_frame.text = notes
    return new


# ---------- 0. Lebenszyklus: cycle left, the four HWZ focus phases explained on the right ----------
from pptx.util import Pt

lc = slide_by_kicker('BLOCK 1  ·  LEBENSZYKLUS')
lc_title = next(sh for sh in lc.shapes if sh.has_text_frame
                and sh.text_frame.text.strip() == 'Daten AI-ready halten ist ein Kreislauf, kein Projekt.')
set_paras(lc_title, ['Daten haben einen Lebenszyklus: vom Sammeln bis zum Löschen.'])
# phases re-labelled in one pass, keyed by the original text, so nothing is remapped twice
SHORT = {
    'Quellen anbinden,': 'Quellen anbinden, Daten laden',
    'Bereinigen,': 'Einmal ablegen, organisiert und sicher',
    'Beschreiben,': 'Bereinigen, verknüpfen, kuratieren',
    'Freshness, Qualität,': 'BI, Data Science, KI-Agenten',
    'Änderungen nachvollziehen,': 'Selten Genutztes günstig aufbewahren',
    'Abfragen, Agenten,': 'Nach Frist sicher entfernen',
    'Sammeln': 'Sammeln', 'Prozessieren': 'Speichern', 'Katalogi-': 'Prozessieren',
    'Überwachen': 'Analysieren', 'Versionieren': 'Archivieren', 'Analysieren': 'Löschen',
}
cycle = [sh for sh in lc.shapes if 0.95 * IN <= sh.top < 6.3 * IN]
for sh in cycle:
    sh.left = sh.left - int(3.55 * IN)
    if sh.has_text_frame:
        first = re.split(r'[\n\x0b]', sh.text_frame.text.strip())[0].strip()
        if first in SHORT:
            set_paras(sh, [SHORT[first]])
desc_proto = next(sh for sh in cycle if sh.has_text_frame and sh.text_frame.text.strip() == SHORT['Quellen anbinden,'])
band = next(sh for sh in lc.shapes if sh.has_text_frame and sh.text_frame.text.strip().startswith('GOVERNANCE'))
set_paras(band, ['QUERSCHNITT  ·  Katalogisieren  ·  Überwachen  ·  Versionieren  ·  Governance — in jeder Phase'])


def lc_text(proto, text, x, y, w, h, size, bold=False, left=True):
    el = copy.deepcopy(proto._element)
    lc.shapes._spTree.append(el)
    sh = lc.shapes[-1]
    sh.left, sh.top, sh.width, sh.height = Inches(x), Inches(y), Inches(w), Inches(h)
    # drop outline/fill copied from the band so panel text sits on the slide background
    for tag in ('a:solidFill', 'a:ln'):
        for e in sh._element.spPr.findall('{http://schemas.openxmlformats.org/drawingml/2006/main}' + tag.split(':')[1]):
            sh._element.spPr.remove(e)
    set_paras(sh, [text])
    for para in sh.text_frame.paragraphs:
        if left:
            para.alignment = 1
        for r in para.runs:
            r.font.size = Pt(size)
            r.font.bold = bold
    return sh


lc_text(band, 'PHASE  ·  WAS PASSIERT  →  WARUM ES ZÄHLT', 6.05, 1.25, 6.7, 0.35, 11, bold=True)
FOCUS = [
    ('1 · Sammeln', 'Datenbanken, SaaS, Dateien und Streams anbinden → eine Quelle der Wahrheit statt Excel-Kopien.'),
    ('2 · Speichern', 'Alles einmal ablegen, in Datenbanken, Schemas, Tabellen → organisiert, sicher, skalierbar.'),
    ('3 · Prozessieren', 'Bereinigen, verknüpfen, kuratieren; Dokumente lesbar machen → verlässliche Zahlen.'),
    ('4 · Analysieren', 'BI, Data Science und KI-Agenten auf kuratierten Daten → Entscheidungen auf geprüfter Basis.'),
    ('5 · Archivieren', 'Selten Genutztes in günstigere Speicherklassen → tiefere Kosten, Daten bleiben abrufbar.'),
    ('6 · Löschen', 'Nach Aufbewahrungsfrist entfernen (Datenschutz, Retention) → weniger Risiko, keine Altlasten.'),
]
for k, (head, what) in enumerate(FOCUS):
    y = 1.68 + k * 0.78
    lc_text(band, head, 6.05, y, 6.7, 0.3, 13, bold=True)
    lc_text(desc_proto, what, 6.05, y + 0.3, 6.7, 0.42, 11)
lc_text(desc_proto, 'Analysieren erzeugt neue Fragen und neue Daten — der Kreislauf beginnt von vorne.',
        0.6, 6.05, 5.2, 0.45, 10, left=False)

# light theme like the other content slides: drop the full-slide dark panel, remap dark-theme colours
A_NS = '{http://schemas.openxmlformats.org/drawingml/2006/main}'
for sh in list(lc.shapes):
    if not sh.has_text_frame or not sh.text_frame.text.strip():
        if sh.width > 12 * IN and sh.height > 7 * IN:
            rm(sh)
LIGHT = {'93C5FD': '1E40AF', '60A5FA': '1E40AF', '94A3B8': '374151', '4B5563': '6B7280', '1A253D': 'EFF6FF', '64748B': '9CA3AF'}
for sh in lc.shapes:
    is_title = sh._element is lc_title._element
    for c in sh._element.iter(A_NS + 'srgbClr'):
        v = c.get('val').upper()
        in_text = any(a.tag == A_NS + 'rPr' for a in c.iterancestors())
        if is_title and v == 'FFFFFF':
            c.set('val', '1F2937')
        elif v in LIGHT and (in_text or v == '1A253D' or (v == '60A5FA' and sh.width > 12 * IN)):
            c.set('val', LIGHT[v])

# all six phases in blue; circles too light for white text are darkened
CIRCLE = {'60A5FA': '3B82F6', '93C5FD': '2563EB'}
for sh in cycle:
    if sh._element.getparent() is None or sh.has_text_frame and sh.text_frame.text.strip():
        continue
    for c in sh._element.spPr.iter(A_NS + 'srgbClr'):
        v = c.get('val').upper()
        if v in CIRCLE:
            c.set('val', CIRCLE[v])
for sh in cycle:
    if sh._element.getparent() is not None:
        sh.top = sh.top + int(0.15 * IN)
lc.notes_slide.notes_text_frame.text = (
    'Kernaussage: Daten haben einen Lebenszyklus — vom Sammeln bis zum Löschen. Auf einer Cloud-Datenplattform läuft er an einem Ort. '
    'Sammeln: Quellen anbinden, Herkunft und Rechte ab Tag 1. '
    'Speichern: einmal ablegen, organisiert in Datenbanken, Schemas und Tabellen. '
    'Prozessieren: bereinigen und kuratieren (Roh → Transformiert → Kuratiert); Dokumente lesbar machen. '
    'Analysieren: BI, Data Science und Agenten auf denselben kuratierten Daten. '
    'Archivieren: selten genutzte Daten in günstigere Speicherklassen verschieben; sie bleiben abrufbar. '
    'Löschen: nach Ablauf der Aufbewahrungsfrist entfernen — Datenschutz und Kosten. Wichtig für KI: Was gelöscht wird, '
    'muss auch aus Kopien, Chunks und Embeddings verschwinden. '
    'Katalogisieren, Überwachen und Versionieren laufen in jeder Phase mit, ebenso die Governance (Band unten). '
    'Warum geschäftskritisch: Ein KI-Agent ist nur so gut wie der schwächste Schritt in diesem Kreislauf. '
    'Die Werkzeuge pro Phase auf Snowflake zeigt die Folie «Lebenszyklus auf Snowflake».')
# ---------- 0c. «Zwei Pfade»: semantic layer on top, raw data below (stack read bottom-up) ----------
zp = slide_by_kicker('BLOCK 1  ·  ZWEI PFADE')
body = [sh for sh in zp.shapes if 1.9 * IN <= sh.top < 6.9 * IN]
mid = (min(sh.top for sh in body) + max(sh.top + sh.height for sh in body)) // 2
upper = [sh for sh in body if sh.top + sh.height // 2 < mid]
lower = [sh for sh in body if sh.top + sh.height // 2 >= mid]
assert upper and lower, (len(upper), len(lower))
up_top, lo_top = min(sh.top for sh in upper), min(sh.top for sh in lower)
for sh in upper:
    sh.top = sh.top + (lo_top - up_top)
for sh in lower:
    sh.top = sh.top - (lo_top - up_top)

# ---------- 0b. new slide before the lifecycle: architecture of a modern data platform ----------
from pptx.enum.shapes import MSO_SHAPE
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR

src = slide_by_kicker('BLOCK 1  ·  PLATTFORM ALS FUNDAMENT')
arch = clone_slide(src, index_of(lc))
TGT = arch  # slide the box/label helpers draw on
kicker_and_title(arch, 'BLOCK 1  ·  MODERNE DATENPLATTFORM', 'Drei Bausteine: Speicher, Compute, Katalog.')
for sh in list(arch.shapes):
    if 1.5 * IN <= sh.top < 6.9 * IN:
        rm(sh)
FONT = None
for r in arch.shapes[0]._element.iter(A_NS + 'latin'):
    FONT = r.get('typeface'); break


def box(x, y, w, h, fill, text='', size=12, color='1F2937', bold=False, line=None, sub=None):
    sh = TGT.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    sh.adjustments[0] = 0.08
    sh.fill.solid(); sh.fill.fore_color.rgb = RGBColor.from_string(fill)
    if line:
        sh.line.color.rgb = RGBColor.from_string(line); sh.line.width = Pt(1)
    else:
        sh.line.fill.background()
    sh.shadow.inherit = False
    tf = sh.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    for m in ('margin_left', 'margin_right', 'margin_top', 'margin_bottom'):
        setattr(tf, m, Inches(0.06))
    subs = [sub] if isinstance(sub, str) else (sub or [])
    lines = [(text, size, bold, color)] + [(s, 14, False, color) for s in subs]
    for i, (t, sz, b, col) in enumerate(lines):
        para = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        para.alignment = PP_ALIGN.CENTER
        r = para.add_run(); r.text = t
        r.font.size = Pt(sz); r.font.bold = b; r.font.color.rgb = RGBColor.from_string(col)
        if FONT:
            r.font.name = FONT
    return sh


def label(x, y, w, text, size=10, color='6B7280', bold=True, align=PP_ALIGN.LEFT):
    sh = TGT.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.3))
    tf = sh.text_frame; tf.word_wrap = True
    for m in ('margin_left', 'margin_right', 'margin_top', 'margin_bottom'):
        setattr(tf, m, 0)
    para = tf.paragraphs[0]; para.alignment = align
    r = para.add_run(); r.text = text
    r.font.size = Pt(size); r.font.bold = bold; r.font.color.rgb = RGBColor.from_string(color)
    if FONT:
        r.font.name = FONT
    return sh


def arrow(x, y, w, h, rot=0):
    return label(x, y, w, '←' if rot else '→', 26, '93C5FD', True, PP_ALIGN.CENTER)


BLUE, MID, LIGHT_BG = '1E3A8A', '2563EB', 'EFF6FF'
# use cases on top: all workloads run on the same platform
label(0.65, 1.6, 12.0, 'USE CASES  ·  ALLE AUF EINER PLATTFORM', 10, '6B7280', True)
for k, t in enumerate(['Data Lake', 'Data Warehousing', 'Data Engineering', 'Data Science', 'KI', 'BI']):
    box(0.65 + k * 2.02, 1.9, 1.9, 0.55, 'FFFFFF', t, 13, BLUE, True, line='93C5FD')
# compute (top) over storage (bottom), catalog spanning both on the right
box(0.65, 2.65, 8.6, 1.5, MID, 'Compute', 22, 'FFFFFF', True,
    sub='Rechnet, wenn gebraucht — jeder Use Case mit eigener, unabhängiger Rechenleistung')
box(0.65, 4.3, 8.6, 1.5, BLUE, 'Speicher', 22, 'FFFFFF', True,
    sub='Alle Daten einmal an einem Ort — Tabellen, JSON, Dokumente')
box(9.45, 2.65, 3.2, 3.15, LIGHT_BG, 'Katalog', 22, BLUE, True, line='93C5FD',
    sub='Was gibt es, was bedeutet es, wer darf es sehen?')
label(0.65, 6.0, 12.0, 'Getrennt skalieren, gemeinsam regeln: viele Nutzer, eine Kopie der Daten, ein Regelwerk.',
      14, '1F2937', True)
label(0.65, 6.4, 12.0, 'Auf Snowflake: Virtual Warehouses · Speicher (inkl. Iceberg) · Horizon Catalog', 11, '6B7280', False)
arch.notes_slide.notes_text_frame.text = (
    'Bevor wir über den Lebenszyklus sprechen: Wie sieht eine moderne Cloud-Datenplattform aus? '
    'Oben die Use Cases: Data Lake, Data Warehousing, Data Engineering, Data Science, KI und BI laufen alle auf derselben Plattform — '
    'früher waren das getrennte Systeme mit eigenen Kopien. Darunter drei Bausteine. '
    'Speicher: alle Daten liegen einmal an einem Ort — Tabellen, halbstrukturierte Daten und Dokumente, idealerweise in offenen Formaten wie Iceberg. '
    'Darin die Zonen Roh, Transformiert, Kuratiert. '
    'Compute: getrennt vom Speicher. Pipelines, BI und KI laufen auf eigenen Rechenclustern, skalieren unabhängig und stören sich nicht; '
    'bezahlt wird nur, wenn gerechnet wird. '
    'Katalog & Governance: die Klammer. Er beantwortet drei Fragen — was gibt es, was bedeutet es, wer darf es sehen — und setzt Rechte, '
    'Masking und Lineage für alle Konsumenten gleich durch, auch für KI-Agenten. '
    'Früher: pro Abteilung ein eigenes System mit eigenen Kopien. Heute: eine Kopie, viele Konsumenten, eine Governance. '
    'Auf Snowflake heissen die Bausteine Speicher (inkl. Iceberg), Virtual Warehouses und Horizon Catalog. '
    'Überleitung: Wie Daten durch diese Plattform fliessen, zeigt der Lebenszyklus auf der nächsten Folie.')

# ---------- 0d. new slide after the lifecycle: lifecycle phases mapped onto the platform ----------
flow = clone_slide(src, index_of(lc) + 1)
TGT = flow
kicker_and_title(flow, 'BLOCK 1  ·  LEBENSZYKLUS AUF DER PLATTFORM', 'Der Lebenszyklus läuft durch eine Plattform.')
for sh in list(flow.shapes):
    if 1.5 * IN <= sh.top < 6.9 * IN:
        rm(sh)
label(0.65, 1.6, 2.9, 'QUELLEN  ·  SAMMELN', 11, '1E40AF', True)
box(0.65, 1.95, 2.9, 3.0, LIGHT_BG, 'SaaS-Apps', 15, BLUE, True, line='93C5FD',
    sub=['', 'Datenbanken', '', 'IoT · Dateien', '', 'Dokumente'])
arrow(3.6, 3.2, 0.5, 0.5)
label(4.15, 1.6, 5.0, 'PLATTFORM  ·  SPEICHERN · PROZESSIEREN · ARCHIVIEREN · LÖSCHEN', 9, '1E40AF', True)
box(4.15, 1.95, 2.45, 3.0, MID, 'Unstrukturiert', 16, 'FFFFFF', True,
    sub=['PDFs, Mails, Bilder', '', 'parsen · chunken', 'embedden'])
box(6.7, 1.95, 2.45, 3.0, BLUE, 'Strukturiert', 16, 'FFFFFF', True,
    sub=['Roh → Transformiert', '→ Kuratiert', '', 'semantische Schicht'])
arrow(9.2, 3.2, 0.5, 0.5)
label(9.75, 1.6, 2.9, 'NUTZUNG  ·  ANALYSIEREN', 11, '1E40AF', True)
box(9.75, 1.95, 2.9, 3.0, LIGHT_BG, 'KI & Agenten', 15, BLUE, True, line='93C5FD',
    sub=['', 'Machine Learning', '', 'Apps', '', 'Analytics / BI'])
box(4.15, 5.1, 5.0, 0.75, 'FFFFFF', 'Governance', 16, BLUE, True, line='93C5FD',
    sub='Katalogisieren · Überwachen · Versionieren')
label(0.65, 6.05, 12.0, 'Eine Kopie der Daten, ein Regelwerk: jede Phase passiert an einem Ort statt in vielen Systemen.',
      14, '1F2937', True)
label(0.65, 6.4, 12.0, 'Compute und Katalog der vorherigen Folie tragen jede Phase; Details pro Werkzeug folgen später.', 11, '6B7280', False)
flow.notes_slide.notes_text_frame.text = (
    'Diese Folie verbindet die zwei vorherigen: die Architektur der Plattform und den Lebenszyklus. '
    'Links die Quellen — SaaS-Apps, Datenbanken, IoT, Dateien, Dokumente. Hier passiert Sammeln. '
    'In der Mitte die Plattform: Speichern, Prozessieren, Archivieren und Löschen passieren hier, einmal und an einem Ort. '
    'Zwei Pfade: unstrukturierte Daten werden geparst, gechunkt und eingebettet; strukturierte Daten laufen von Roh über Transformiert '
    'zu Kuratiert und bekommen eine semantische Schicht. '
    'Rechts die Nutzung: KI und Agenten, Machine Learning, Apps und BI — das ist Analysieren. Alle lesen dieselben kuratierten Daten. '
    'Unten die Governance: Katalogisieren, Überwachen und Versionieren laufen in jeder Phase mit — das ist das Band aus der Kreislauf-Folie. '
    'Kernaussage: Weil alles auf einer Plattform liegt, gibt es eine Kopie und ein Regelwerk — genau das braucht KI. '
   )

anchor = slide_by_kicker('BLOCK 1  ·  PLATTFORM ALS FUNDAMENT')

# ---------- 1. Lebenszyklus auf Snowflake ----------
s1 = table_slide(
    anchor,
    'BLOCK 1  ·  LEBENSZYKLUS AUF SNOWFLAKE',
    'Jede Phase des Lebenszyklus hat ein Werkzeug.',
    [
        ['Phase', 'Auf Snowflake (Beispiel)', 'Was es für KI leistet'],
        ['1 · Sammeln', 'Openflow-Connectoren, Snowpipe / Streaming, Marketplace und Data Sharing', 'Quellen ohne Kopierketten anbinden; Herkunft ab Tag 1'],
        ['2 · Prozessieren', 'Dynamic Tables, dbt Projects, Tasks; AI_PARSE_DOCUMENT für PDFs', 'Inkrementell und deklarativ; Dokumente werden abfragbar'],
        ['3 · Katalogisieren', 'Horizon Catalog: Beschreibungen, Tags, Classification, Contacts', 'Bedeutung und Verantwortung liegen bei den Daten'],
        ['4 · Überwachen', 'Data Metric Functions (Frische, Nullwerte, Duplikate), Alerts', 'Qualität per Infrastruktur, nicht per Konvention'],
        ['5 · Versionieren', 'Time Travel, Zero-Copy Clone, Git-Integration', 'Stand reproduzieren, gefahrlos testen, zurückrollen'],
        ['6 · Analysieren', 'Semantic Views, Cortex Agents, Snowflake Intelligence', 'Menschen und Agenten auf denselben kuratierten Daten'],
    ],
    'Eine Plattform, ein Regelwerk: Governance gilt in jeder Phase — nicht als Nachbearbeitung.',
    'Die Kreislauf-Folie hat die Phasen herstellerneutral gezeigt. Hier dasselbe am Beispiel Snowflake: pro Phase ein Werkzeug. '
    'Nicht die Produktnamen lernen, sondern das Muster: Jede Phase wird von der Plattform automatisiert statt per Handarbeit. '
    'Sammeln: Openflow (Connectoren für Datenbanken, SaaS, SharePoint und Co.), Snowpipe für Dateien und Streams, Data Sharing ohne Kopie. '
    'Prozessieren: Dynamic Tables halten Ergebnisse inkrementell aktuell; Dokumente werden mit AI_PARSE_DOCUMENT lesbar. '
    'Katalogisieren: nächste Folie. Überwachen: Data Metric Functions messen Frische, Nullwerte und Duplikate; Alerts melden Abweichungen. '
    'Versionieren: Time Travel zeigt den Stand von gestern; Clones erlauben Tests ohne Kopierkosten. '
    'Analysieren: die semantische Schicht und Agenten — das bauen wir in Block 2 und 3.')

# ---------- 2. Katalogisieren ----------
s2 = table_slide(
    s1,
    'BLOCK 1  ·  KATALOGISIEREN AUF SNOWFLAKE',
    'Technik katalogisiert sich selbst — Bedeutung liefert ihr.',
    [
        ['Wann', 'Was katalogisiert wird', 'Auf Snowflake (Beispiel)'],
        ['Beim Laden · automatisch', 'Spalten, Typen, Owner-Rolle, Lineage, Zugriffe', 'Horizon Catalog, Lineage, Access History'],
        ['Direkt danach · automatisch', 'Sensible Daten erkennen und markieren', 'Classification Profile: Auto-Klassifizierung und System-Tags'],
        ['Beim Kuratieren', 'Beschreibungen für Tabellen und Spalten', 'COMMENT; Cortex schlägt vor, ein Mensch prüft'],
        ['Beim Kuratieren', 'Domäne, Stufe, Kostenstelle, Datenklasse', 'Object Tags, an Schemas vererbt'],
        ['Beim Kuratieren', 'Wer ist zuständig, wer genehmigt Zugriff?', 'Contacts: Steward, Approver, Support, Security'],
        ['Vor dem KI-Einsatz', 'Metriken, Beziehungen, Synonyme, geprüfte Fragen', 'Semantic View — bauen wir in Block 2'],
    ],
    'Je näher die Daten an der KI sind, desto mehr Kontext braucht es. Katalogisieren ist ein Pipeline-Schritt, kein Projekt.',
    'Katalogisieren ist kein einmaliges Inventar-Projekt. Die ersten zwei Zeilen erledigt die Plattform selbst: '
    'Technische Metadaten, Lineage und Zugriffe entstehen aus dem Betrieb; ein Classification Profile erkennt PII regelmässig und setzt Tags. '
    'Die übrigen Zeilen sind fachliche Arbeit: Beschreibungen (Cortex kann Vorschläge machen, gespeichert wird erst nach Prüfung), '
    'Tags für Domäne und Datenklasse, Contacts mit klarer Rolle. Externe Werkzeuge wie dbt, Power BI oder Tableau lassen sich über Connectoren '
    'in denselben Katalog holen. Die letzte Zeile ist der Kontext, den ein Agent zur Inferenzzeit tatsächlich liest — die Semantic View. '
    'Bezug zu den 6 Cs: Contextual und Compliant entstehen hier, Correlated kommt aus der Lineage.')

# ---------- 3. Governance auf Snowflake ----------
s3 = card_slide(
    s2,
    'BLOCK 1  ·  GOVERNANCE AUF SNOWFLAKE',
    'Einmal definiert, für Menschen und Agenten durchgesetzt.',
    [
        ('1 · Rollen (RBAC)', 'Rechte hängen an Rollen, nie an Personen. Ein Agent arbeitet mit der Rolle der fragenden Person.'),
        ('2 · Masking Policies', 'Spalten werden je Rolle maskiert; tag-basiert gleich für alle PII-Spalten auf einmal.'),
        ('3 · Row Access Policies', 'Zeilen je Rolle oder Region gefiltert: dieselbe Abfrage, andere Ergebnismenge.'),
        ('4 · Classification', 'PII automatisch erkennen und taggen — bevor sie in Chunks und Embeddings landet.'),
        ('5 · Lineage', 'Von der Quelle bis zur Semantic View nachvollziehbar, auch auf Spaltenebene.'),
        ('6 · Access History', 'Wer hat wann welche Spalte gelesen — auch wenn ein Agent gefragt hat.'),
        ('7 · Datenqualität', 'Data Metric Functions laufen nach Zeitplan; Ergebnisse sind im Katalog sichtbar.'),
        ('8 · Teilen ohne Kopie', 'Data Sharing statt Exporten; der Anbieter behält die Kontrolle und kann Zugriff entziehen.'),
    ],
    'Die Governance-Folie hat das Prinzip gezeigt: kuratiert abfragen, dieselben Kontrollen für alle. Hier, wie Snowflake es technisch umsetzt. '
    'Kernaussage: Die Regeln sitzen bei den Daten, nicht in der Anwendung. Deshalb gelten sie automatisch auch für Agenten, Notebooks und BI-Tools. '
    '1–3 schützen (wer sieht was), 4 erkennt (wo liegen sensible Daten), 5–6 weisen nach (woher, wer), 7 misst, 8 teilt kontrolliert. '
    'Wichtig für KI: Was einmal in einem Embedding steckt, lässt sich nicht maskieren — deshalb klassifizieren vor dem Embedden. '
    'Bezug zu den 6 Cs: Compliant (1–4, 8), Correlated (5–6), Clean und Current (7).')

# ---------- 4. Rollen im Datenmanagement ----------
s4 = card_slide(
    s3,
    'BLOCK 1  ·  ROLLEN IM DATENMANAGEMENT',
    'Jede Phase braucht einen Namen, der sie verantwortet.',
    [
        ('Data Owner', 'Fachbereich: verantwortet Zweck, Qualitätsanspruch und Freigabe des Zugriffs.'),
        ('Data Steward', 'Pflegt Bedeutung: Beschreibungen, Glossar, Tags, Metrikdefinitionen.'),
        ('Data Engineering', 'Plattform-Team: baut Pipelines, sichert Frische und Qualität, betreibt die Plattform.'),
        ('Security & Compliance', 'Definiert Klassifizierung, Policies und Audit; prüft KI-spezifische Risiken.'),
        ('Sammeln · Prozessieren', 'Engineering setzt um; der Owner entscheidet, welche Quellen der Use Case braucht.'),
        ('Katalogisieren', 'Steward beschreibt; der Owner gibt Metriken frei. Auf Snowflake als Contact hinterlegt.'),
        ('Überwachen', 'Engineering betreibt Checks, Alerts und Versionen; der Steward meldet fachliche Fehler.'),
        ('Analysieren', 'Analysten, Fachbereich und Agenten konsumieren; der Owner genehmigt Zugriffe.'),
    ],
    'Obere Reihe: vier Rollen. Untere Reihe: wer in welcher Lebenszyklus-Phase was tut. Titel sind nicht entscheidend — in kleinen Firmen '
    'trägt eine Person mehrere Hüte. Entscheidend ist, dass jede Phase einen Namen hat. '
    'Auf Snowflake wird das sichtbar gemacht: Contacts hängen an Datenbank, Schema oder Tabelle (Zwecke: Steward, Approver, Support, '
    'Security & Compliance) und werden vererbt. Wer im Katalog eine Tabelle findet, sieht sofort, wen er fragen muss. '
    'Typischer Fehler: KI-Projekte ohne Data Owner — dann fühlt sich niemand für falsche Antworten zuständig. '
    'Frage an den Raum: Wer ist bei euch Owner der wichtigsten Kennzahl?')

# ---------- 5. Zwei Faktoren für AI Readiness (before «6 Cs») ----------
six = slide_by_kicker('BLOCK 1  ·  6 Cs')
two = clone_slide(src, index_of(six))
kicker_and_title(two, 'BLOCK 1  ·  ZWEI FAKTOREN', 'AI Readiness lässt sich an zwei Fragen messen.')
for sh in list(two.shapes):
    if 1.5 * IN <= sh.top < 6.9 * IN:
        rm(sh)
TGT = two
label(0.65, 1.6, 5.9, 'FRAGE 1  ·  GIBT ES GUTE DATEN FÜR DIE KI?', 11, '1E40AF', True)
box(0.65, 1.95, 5.9, 3.55, '2563EB', 'Consumption-ready Tables', 22, 'FFFFFF', True,
    sub=['Die Tabellen, mit denen Analysten wirklich arbeiten:', 'oft abgefragt, schnell, aktuell.', '',
         'Erkennbar an Signalen:', 'Lesevolumen · Anzahl Nutzer · BI-Nutzung', 'Antwortzeit · Aktualität'])
label(6.75, 1.6, 5.9, 'FRAGE 2  ·  FINDET UND NUTZT DIE KI SIE RICHTIG?', 11, '1E40AF', True)
box(6.75, 1.95, 5.9, 3.55, '1E3A8A', 'Semantic Views', 22, 'FFFFFF', True,
    sub=['Die Metadaten, die die KI zum richtigen Abfragen braucht:', '',
         'Primärschlüssel · Beziehungen', 'Business-Metriken · Spaltenbeschreibungen', 'geprüfte Beispielabfragen', '',
         'Ohne sie rät die KI Tabellen, Spalten und Joins.'])
box(0.65, 5.7, 12.0, 0.75, 'EFF6FF', 'Hoher AI Readiness Score = beide Bedingungen erfüllt: die richtigen Tabellen existieren und die KI hat die Metadaten, um sie korrekt zu nutzen.',
    13, '1E3A8A', True, line='93C5FD')
two.notes_slide.notes_text_frame.text = (
    'Snowflake hat untersucht, was Konten mit gut funktionierenden KI-Agenten gemeinsam haben. Ergebnis: AI Readiness lässt sich auf zwei messbare Fragen herunterbrechen. '
    'Frage 1 — gibt es gute Datenbestände für die KI? Das sind Consumption-ready Tables: die Tabellen, auf die Analysten tatsächlich zugreifen, die schnell antworten und aktuelle Daten enthalten. '
    'Man erkennt sie nicht an einem Etikett, sondern am Verhalten: wie oft gelesen wird, von wie vielen Personen, ob BI-Tools sie nutzen, wie schnell Abfragen laufen und wie frisch die Daten sind. '
    'Frage 2 — findet die KI diese Tabellen und fragt sie korrekt ab? Dafür gibt es Semantic Views: Primärschlüssel, Beziehungen, Metriken, Beschreibungen und geprüfte Beispielabfragen. '
    'Ohne diese semantische Schicht rät die KI Tabellennamen, Spalten, Joins und Aggregationen. '
    'Ein hoher AI Readiness Score heisst: beides ist erfüllt. Bezug zu den 6 Cs: Frage 1 deckt v. a. Consumable und Current ab, Frage 2 Contextual. '
    'Der Score misst nur die strukturierte Seite (Text-to-SQL), nicht RAG auf Dokumenten. In Block 2 bauen wir genau diese zwei Dinge.')

# ---------- unique shape ids + page numbers ----------
for s in p.slides:
    seen, nid = set(), max((sh.shape_id for sh in all_shapes(s)), default=1) + 1
    for sh in all_shapes(s):
        if sh.shape_id in seen:
            sh._element._nvXxPr.cNvPr.id = nid; nid += 1
        seen.add(sh.shape_id)
for i, s in enumerate(p.slides, 1):
    for sh in s.shapes:
        if sh.has_text_frame and sh.left is not None and abs(sh.left - 11.25 * IN) < 0.1 * IN \
                and abs(sh.top - 7.04 * IN) < 0.1 * IN and sh.width < 2 * IN:
            if re.fullmatch(r'\d*', sh.text_frame.text.strip()):
                set_paras(sh, [str(i)])

p.save(DST)
print('saved', DST, 'slides', len(p.slides), 'new at', [index_of(s) + 1 for s in (s1, s2, s3, s4)])
