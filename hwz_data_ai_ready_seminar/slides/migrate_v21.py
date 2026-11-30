"""Migrate the deck from three layers to two (Rohdaten + semantische Schicht) and add the new slides.

Usage: python3 migrate_v21.py <in.pptx> <out.pptx>
Shapes are located by their text and position, not by shape id, so the script survives Google-Slides round-trips.
"""
import copy, re, sys
from pptx import Presentation
from pptx.util import Inches

SRC, DST = sys.argv[1], sys.argv[2]
p = Presentation(SRC)
IN = 914400
SLIDE_W = p.slide_width
log = []


def slides():
    return list(p.slides)


def slide_by_kicker(prefix):
    for s in p.slides:
        for sh in s.shapes:
            if sh.has_text_frame and sh.text_frame.text.strip().upper().startswith(prefix.upper()):
                return s
    raise KeyError(prefix)


def find(s, text, exact=True):
    for sh in all_shapes(s):
        if sh.has_text_frame:
            t = sh.text_frame.text.strip()
            if (t == text) if exact else t.startswith(text):
                return sh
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


def behind(s, sh):
    """Smallest untexted shape that contains a text box (its card/row background), or None."""
    best = None
    for o in s.shapes:
        if o is sh or o.width is None or (o.has_text_frame and o.text_frame.text.strip()):
            continue
        if o.left <= sh.left + 1000 and o.top <= sh.top + 1000 and \
           o.left + o.width >= sh.left + sh.width - 1000 and o.top + o.height >= sh.top + sh.height - 20000:
            if o.width >= SLIDE_W * 0.9:  # full-slide background or frame
                continue
            if best is None or o.width * o.height < best.width * best.height:
                best = o
    return best


# ---------- 1. global text replacements ----------
PARA = {
    '1. Wo? Drei Schichten': '1. Wo? Zwei Schichten',
    'Physisch → logisch → semantisch': 'Rohdaten → semantische Schicht',
    'Physisch → logisch → semantisch. Die Lücke auf der richtigen Schicht beheben.':
        'Rohdaten → semantische Schicht. Die Lücke auf der richtigen Schicht beheben.',
    'BLOCK 1  ·  DREI SCHICHTEN': 'BLOCK 1  ·  ZWEI SCHICHTEN',
    'Dieselben Daten, drei Schichten: physisch, logisch, semantisch.':
        'Dieselben Daten, zwei Schichten: Rohdaten und Semantik.',
    'Physisch (+ logische Integrität)': 'Rohdaten',
    'Logisch + semantisch': 'Rohdaten + semantische Schicht',
    'Physische Bereitstellung': 'Rohdaten',
    'Physisch + Pipeline': 'Rohdaten + Pipeline',
    'Alle drei': 'Beide',
    'BLOCK 1  ·  PHYSISCH': 'BLOCK 1  ·  ROHDATEN',
    'Physisch: Lässt es sich lesen und schnell liefern?': 'Rohdaten: Lässt es sich lesen und schnell liefern?',
    'BLOCK 1  ·  LOGISCH': 'BLOCK 1  ·  ROHDATEN',
    'Logisch: Weiss jedes Objekt, wer es ist und wozu es gehört?':
        'Rohdaten: Weiss jedes Objekt, wer es ist und wozu es gehört?',
    'BLOCK 1  ·  SEMANTISCH': 'BLOCK 1  ·  SEMANTISCHE SCHICHT',
    'Semantisch: Versteht der Agent, was die Zahl bedeutet?':
        'Semantische Schicht: Versteht der Agent, was die Zahl bedeutet?',
    'Ist die Lücke physisch, logisch oder semantisch?': 'Liegt die Lücke in den Rohdaten oder in der Semantik?',
    'DREI SCHICHTEN': 'ZWEI SCHICHTEN',
    '3 Schichten × 2 Typen': '2 Schichten × 2 Typen',
}
SUB = [
    ('(logisch + semantisch)', '(Schlüssel + Semantik)'),
    ('Merksatz für alle drei Schicht-Folien', 'Merksatz für alle Schicht-Folien'),
    ('CR-Tables liegen auf der physischen + logischen Schicht', 'CR-Tables liegen auf der Rohdaten-Schicht'),
    ('Semantic Views sind der logische/semantische Vertrag', 'Semantic Views sind der semantische Vertrag'),
    ('je drei Schnitte', 'je zwei Schnitte'),
    ('Von unten nach oben lesen: KI konsumiert die oberste Schicht; Fehler in der untersten Schicht setzen sich trotzdem durch.',
     'Von unten nach oben lesen: KI konsumiert die semantische Schicht; Fehler in den Rohdaten setzen sich trotzdem durch. '
     'Rohdaten umfasst Speicher und Struktur (Typen, Dateien, Schlüssel, Beziehungen, Chunks); die semantische Schicht gibt ihnen Bedeutung.'),
]


def fix_frame(tf):
    for para in tf.paragraphs:
        t = ''.join(r.text for r in para.runs)
        new = PARA.get(t.strip(), t)
        for a, b in SUB:
            new = new.replace(a, b)
        if new != t and para.runs:
            para.runs[0].text = new
            for r in para.runs[1:]:
                r._r.getparent().remove(r._r)
            log.append(('text', t[:50], '→', new[:50]))


for s in p.slides:
    for sh in all_shapes(s):
        if sh.has_text_frame:
            fix_frame(sh.text_frame)
    if s.has_notes_slide:
        fix_frame(s.notes_slide.notes_text_frame)

# ---------- 2. slide «Zwei Schichten»: three bands -> two ----------
s = slide_by_kicker('BLOCK 1  ·  ZWEI SCHICHTEN')
top_l, mid_l, low_l = find(s, 'SCHICHT 3', False), find(s, 'SCHICHT 2', False), find(s, 'SCHICHT 1', False)
desc = sorted([sh for sh in s.shapes if sh.has_text_frame and sh.left > 3 * IN and 1.5 * IN < sh.top < 6.5 * IN],
              key=lambda x: x.top)
top_d, mid_d, low_d = desc
for sh in (mid_l, mid_d):
    b = behind(s, sh)
    if b is not None: rm(b)
    rm(sh)
set_paras(top_l, ['SCHICHT 2  ·  OBEN', 'Semantische Schicht'])
set_paras(low_l, ['SCHICHT 1  ·  UNTEN', 'Rohdaten'])
set_paras(top_d, ['Was bedeutet es, und wie rechnen wir es?',
                  'KPIs, Synonyme, verifizierte Fragen. Dokumente: Titel, Abschnitt, Entitäten, Zweck des Chunks.'])
set_paras(low_d, ['Wo liegt es, und wie ist es strukturiert?',
                  'Tabellen, Dateien, Datentypen, Indizes, Vektorspeicher; Entitäten, Schlüssel, Beziehungen. '
                  'Dokumente: PDF auf der Stage, geparster Text, Embedding-Spalte, chunk_id → document_id.'])
for sh, t, h in ((top_l, 1.78, 2.2), (top_d, 1.78, 2.2), (low_l, 4.2, 2.6), (low_d, 4.2, 2.6)):
    b = behind(s, sh)
    for o in (sh, b):
        if o is not None:
            o.top, o.height = Inches(t), Inches(h)

# ---------- 3. slide «Beispiel»: drop Logisch row ----------
s = slide_by_kicker('BLOCK 1  ·  BEISPIEL')
lab_log, lab_phy = find(s, 'Logisch'), find(s, 'Physisch')
row = lambda lab: sorted([sh for sh in s.shapes if sh.has_text_frame and abs(sh.top - lab.top) < 20000], key=lambda x: x.left)
log_row, phy_row = row(lab_log), row(lab_phy)
for sh in log_row:
    rm(sh)
set_paras(phy_row[0], ['Rohdaten'])
set_paras(phy_row[1], ['Tabelle mit Betrag (NUMBER), Datum (TIMESTAMP); TRANSAKTION → KUNDE mit Primär-/Fremdschlüssel'])
set_paras(phy_row[2], ['PDF auf der Stage; Texttabelle; Embedding + Index; Dokument → Abschnitte → Chunks'])
for sh in phy_row:
    sh.top, sh.height = log_row[0].top, Inches(1.2)
set_paras(find(s, 'Semantisch'), ['Semantische Schicht'])

# ---------- 4. matrices (blueprint + handout): merge Logisch/Physisch rows ----------
def merge_matrix(s):
    lab_log, lab_phy = find(s, 'LOGISCH'), find(s, 'PHYSISCH')
    sub_log = min((sh for sh in s.shapes if sh.has_text_frame and sh.text_frame.text.strip() == 'Struktur'), key=lambda x: abs(x.top - lab_log.top))
    sub_phy = min((sh for sh in s.shapes if sh.has_text_frame and sh.text_frame.text.strip() == 'Speicher'), key=lambda x: abs(x.top - lab_phy.top))
    rect_log, rect_phy = behind(s, lab_log), behind(s, lab_phy)
    top, bottom = rect_log.top, rect_phy.top + rect_phy.height
    rect_phy.top, rect_phy.height = top, bottom - top
    lab_phy.top, sub_phy.top = lab_log.top, sub_log.top
    set_paras(lab_phy, ['ROHDATEN']); set_paras(sub_phy, ['Speicher + Struktur'])
    for sh in (rect_log, lab_log, sub_log):
        rm(sh)
    # cells of the two rows
    shapes = list(s.shapes)
    cells = [c for c in shapes if not (c.has_text_frame and c.text_frame.text.strip())
             and abs(c.height - rect_phy.height / 2) < 0.4 * IN and c.width < 2 * IN and c.left > rect_phy.left + rect_phy.width]
    mids = [c for c in cells if abs(c.top - top) < 0.15 * IN]
    lows = [c for c in cells if c.top > top + 0.5 * IN and c.top < bottom]
    chips = [c for c in shapes if c.height < 0.3 * IN and c.width > 1.0 * IN and c.top > top and c.top < bottom
             and c.left > rect_phy.left + rect_phy.width]
    inside = lambda x, c: c.left <= x.left < c.left + c.width and c.top <= x.top < c.top + c.height
    for up in mids:
        lo = min(lows, key=lambda c: abs(c.left - up.left))
        up_chips = [x for x in chips if inside(x, up)]
        labels = {x.text_frame.text.strip() for x in up_chips if x.has_text_frame and x.text_frame.text.strip()}
        slot = len([x for x in up_chips if not (x.has_text_frame and x.text_frame.text.strip())])
        lo_chips = [x for x in chips if inside(x, lo)]
        for box in [x for x in lo_chips if not (x.has_text_frame and x.text_frame.text.strip())]:
            txt = next((x for x in lo_chips if x.has_text_frame and x.text_frame.text.strip() and abs(x.top - box.top) < 0.05 * IN), None)
            label = txt.text_frame.text.strip() if txt else None
            if label in labels:
                rm(box); txt is not None and rm(txt); continue
            labels.add(label)
            dy = up.top + int(0.09 * IN) + slot * int(0.30 * IN) - box.top
            box.top += dy
            if txt is not None: txt.top += dy
            slot += 1
        up.height = lo.top + lo.height - up.top
        rm(lo)
    log.append(('matrix merged', len(mids)))


merge_matrix(slide_by_kicker('BLOCK 1  ·  WIE ALLES ZUSAMMENHÄNGT'))
merge_matrix(slide_by_kicker('ANHANG  ·  HANDOUT'))

# ---------- 5. appendix: three stacked boxes -> two ----------
s = slide_by_kicker('ANHANG  ·  BLOCK 4')
lab_log, lab_phy = find(s, 'LOGISCH'), find(s, 'PHYSISCH')
d_log = min((sh for sh in s.shapes if sh.has_text_frame and sh.text_frame.text.strip() and sh is not lab_log
             and abs(sh.left - lab_log.left) < 0.05 * IN and 0 < sh.top - lab_log.top < 0.5 * IN), key=lambda x: x.top)
d_phy = min((sh for sh in s.shapes if sh.has_text_frame and sh.text_frame.text.strip() and sh is not lab_phy
             and abs(sh.left - lab_phy.left) < 0.05 * IN and 0 < sh.top - lab_phy.top < 0.5 * IN), key=lambda x: x.top)
box_log, box_phy = behind(s, lab_log), behind(s, lab_phy)
arrows = sorted([sh for sh in s.shapes if sh.has_text_frame and sh.text_frame.text.strip() == '↓'], key=lambda x: x.top)
top = box_log.top
for sh in (box_log, lab_log, d_log):
    rm(sh)
if len(arrows) > 1:
    rm(arrows[-1])
dy = top - box_phy.top
for sh in (lab_phy, d_phy):
    sh.top += dy
box_phy.top, box_phy.height = top, Inches(1.4)
d_phy.height = Inches(0.9)
set_paras(lab_phy, ['ROHDATEN'])
set_paras(d_phy, ['Tabellen, Typen, Keys,', 'Embeddings, Chunks'])

# ---------- 6. «Prüfungen pro Schicht»: two lines ----------
s = slide_by_kicker('BLOCK 1  ·  PRÜFUNGEN PRO SCHICHT')
l_phy, l_log, l_sem = find(s, 'Physisch:', False), find(s, 'Logisch:', False), find(s, 'Semantisch:', False)
set_paras(l_phy, ['Rohdaten: Parsing, Datentypen, Format, Latenz, Embeddings/Index, Aktualität, Maskierung, '
                  'Schlüssel, Beziehungen, Chunk-Graph, Row Access — keine KPI-Definitionen.'])
set_paras(l_sem, ['Semantische Schicht: Beschreibungen, Glossar, Metriken, verifizierte Fragen, Quellenangaben, Zweckbindung.'])
l_sem.top = l_log.top
rm(l_log)

# ---------- helpers for new slides ----------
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
    cells = [sh for sh in s.shapes if sh.has_text_frame and top_min * IN <= sh.top < 6.9 * IN and sh.width < 6 * IN]
    rows = {}
    for c in cells:
        key = next((k for k in rows if abs(k - c.top) < 20000), c.top)
        rows.setdefault(key, []).append(c)
    return [sorted(rows[k], key=lambda x: x.left) for k in sorted(rows)]


def kicker_and_title(s, kicker, title):
    shs = sorted([sh for sh in s.shapes if sh.has_text_frame and sh.top < 1.6 * IN], key=lambda x: x.top)
    set_paras(shs[0], [kicker])
    set_paras(shs[1], [title])


# ---------- 7. new slide: Semantik für RAG (after «Semantische Schicht») ----------
sem = slide_by_kicker('BLOCK 1  ·  SEMANTISCHE SCHICHT')
new = clone_slide(sem, index_of(sem) + 1)
kicker_and_title(new, 'BLOCK 1  ·  SEMANTIK FÜR RAG', 'Semantik für RAG: Findet die Suche die richtige Passage?')
rows = grid(new, 1.7)
DATA = [
    ['Wo', 'C', 'Was', 'Snowflake-Beispiel'],
    ['Parsing', 'Contextual', 'Struktur erhalten: Überschriften, Tabellen', 'AI_PARSE_DOCUMENT (LAYOUT); Split nach Markdown-Header'],
    ['Chunk', 'Contextual', 'Titel + Abschnittspfad vor den Text', '«Kreditpolitik › Blankolimite KMU: …»'],
    ['Chunk-Metadaten', 'Contextual + Compliant', 'Dokumenttyp, Entitäten, Gültigkeit, ACL', 'AI_CLASSIFY, AI_EXTRACT → eigene Spalten'],
    ['Search Service', 'Consumable', 'Metadaten filterbar; hybride Suche', 'Cortex Search ATTRIBUTES (doc_type, gueltig_ab)'],
    ['Agent + Evaluation', 'Correlated + Consumable', 'Tool-Beschreibung, Quellen, Recall@k', 'Search-Tool im Agent; id/title_column; gelabelte Fragen'],
]
assert len(rows) >= 6 and all(len(r) == 4 for r in rows[:6]), [len(r) for r in rows]
for r, vals in zip(rows, DATA):
    for c, v in zip(r, vals):
        set_paras(c, [v])
new.notes_slide.notes_text_frame.text = (
    'Semantic Views sind die Semantik für Text-to-SQL. Für RAG gibt es kein einzelnes Objekt; die Semantik sitzt an vier Stellen: '
    'beim Parsing (Struktur erhalten), am Chunk (Titel + Abschnittspfad, Metadaten als Spalten), im Search Service (Attribute als Filter) '
    'und im Agent (Tool-Beschreibung, Quellenangaben, Evaluation mit gelabelten Fragen). Brücke zur strukturierten Seite: customer_id am Chunk '
    'und ein gemeinsames Glossar für Synonyme der Semantic View und Chunk-Tags. Der AI Readiness Score misst nichts davon.')

# ---------- 8. new slide: Phasen für KI steuern (after «HWZ-Verben») ----------
verbs = slide_by_kicker('BLOCK 1  ·  HWZ-VERBEN')
new = clone_slide(verbs, index_of(verbs) + 1)
kicker_and_title(new, 'BLOCK 1  ·  PHASEN FÜR KI STEUERN', 'Jede Phase zahlt auf die 6 Cs ein')
rows = grid(new, 1.7)
DATA = [
    ['Phase', 'Was es für KI bedeutet', 'C  ·  Schicht'],
    [None, 'Nur Quellen, die der Use Case braucht; Herkunft und Rechte ab Tag 1', 'Compliant, Correlated  ·  Rohdaten'],
    [None, 'Bereinigen, Typen; Dokumente parsen, chunken, embedden', 'Clean, Consumable  ·  Rohdaten'],
    [None, 'Bedeutung maschinenlesbar bei den Daten — die KI kennt kein Teamwissen', 'Contextual, Compliant  ·  Semantisch'],
    [None, 'Veraltete Daten oder Vektoren = selbstsicher falsche Antworten', 'Current, Clean  ·  Beide'],
    [None, 'Welcher Stand, welche Metrik, welche Policy-Version galt?', 'Correlated, Current  ·  Beide'],
    [None, 'Agent auf dem semantischen Vertrag; nie mehr Rechte als der User; Quelle zur Antwort', 'Compliant, Correlated  ·  Semantisch'],
]
assert len(rows) >= 7 and all(len(r) == 3 for r in rows[:7]), [len(r) for r in rows]
for k, (r, vals) in enumerate(zip(rows, DATA)):
    for c, v in zip(r, vals):
        if v is not None:
            set_paras(c, [v])
    if k:
        for c in r:
            c.top, c.height = Inches(2.28 + (k - 1) * 0.68), Inches(0.68)
for sh in new.shapes:
    if sh.has_text_frame and sh.text_frame.text.strip().startswith('→'):
        set_paras(sh, ['Steuern heisst: Verantwortliche pro Phase · messbar über die 6 Cs · durch die Plattform automatisiert · als Kreislauf betrieben.'])
        sh.top, sh.height = Inches(6.42), Inches(0.5)
new.notes_slide.notes_text_frame.text = (
    'Die vorherige Folie sagt, was ihr in jeder Phase tut; diese, warum es für KI zählt und woran ihr es messt. '
    'Steuern: 1) Rollen — Data Engineering prozessiert, der Fachbereich katalogisiert, SLA-Verantwortliche überwachen. '
    '2) Messbar — jede Phase prüft ihre Cs auf der passenden Schicht. 3) Automatisiert — Aktualität, Qualität, Zugriff '
    'durch Infrastruktur, nicht durch Konvention. 4) Kreislauf — Erkenntnisse aus der Analyse fliessen zurück '
    '(fehlende Quelle → Sammeln, falsche Antwort → Katalogisieren). '
    'Bergbahn AG: Gebührentabelle + Kreditpolitik.pdf sammeln → deduplizieren, PDF chunken → Metrik «Nettoertrag Gebühren» '
    'und Chunk-Tags «Blankolimite, KMU» → sind die Buchungen von heute drin? → welche Policy-Version galt? → Agent beantwortet '
    'das Briefing mit Quellenangabe.')
# same tightening on the original verbs slide so its takeaway line is visible
rows = grid(verbs, 2.2)
for k, r in enumerate(rows[:6]):
    for c in r:
        c.top, c.height = Inches(2.28 + k * 0.68), Inches(0.68)
for sh in verbs.shapes:
    if sh.has_text_frame and sh.text_frame.text.strip().startswith('→') and sh.top > 7 * IN:
        sh.top, sh.height = Inches(6.42), Inches(0.5)

# ---------- 9. new slide: Plattform als Fundament (before the blueprint) ----------
ex = slide_by_kicker('BLOCK 1  ·  BEISPIEL')
bp = slide_by_kicker('BLOCK 1  ·  WIE ALLES ZUSAMMENHÄNGT')
new = clone_slide(ex, index_of(bp))
kicker_and_title(new, 'BLOCK 1  ·  PLATTFORM ALS FUNDAMENT',
                 'Ein stabiles KI-Fundament: Daten, Bedeutung, Governance und KI an einem Ort.')
rows = grid(new, 1.7)
label_proto = copy.deepcopy(rows[1][0]._element)
cell_proto = copy.deepcopy(rows[1][1]._element)
for r in rows:
    for c in r:
        rm(c)
CARDS = [
    ('1 · Ein Fundament', 'Tabellen, JSON und Dokumente auf einer Plattform, unter denselben Regeln; offene Formate (Iceberg).'),
    ('2 · Speicher ≠ Compute', 'Unabhängig skalieren; KI-Workloads und BI stören sich nicht; Kosten pro Workload.'),
    ('3 · Zwei Schichten', 'Rohdaten: zuverlässig, aktuell, mit Schlüsseln. Semantische Schicht: Semantic Views + Chunk-Metadaten.'),
    ('4 · Governance eingebaut', 'Tags, Masking, Row Access gelten auch für Agenten. PII vor dem Embedden klassifizieren.'),
    ('5 · KI bei den Daten', 'LLM-Funktionen, Suche, Agenten innerhalb der Governance-Grenze (Cortex AISQL, Search, Agents).'),
    ('6 · Aktualität per Infrastruktur', 'Inkrementelle Pipelines, SLAs, Monitoring, Alerts; neu embedden bei Quelländerung.'),
    ('7 · Nachvollziehbar', 'Lineage, Time Travel, Git; jede Antwort mit Quelle, Metrikdefinition und Version.'),
    ('8 · Messbar und offen', '6-C-Scorecard, Evaluationen vorher/nachher; offene APIs, MCP, Sharing ohne Kopien.'),
]
for i, (title, body) in enumerate(CARDS):
    x = 0.65 + (i % 4) * 3.03
    y = 1.7 + (i // 4) * 2.55
    for proto, text, top, h in ((label_proto, title, y, 0.5), (cell_proto, body, y + 0.5, 1.9)):
        el = copy.deepcopy(proto); new.shapes._spTree.append(el)
        sh = new.shapes[-1]
        sh.left, sh.top, sh.width, sh.height = Inches(x), Inches(top), Inches(2.9), Inches(h)
        set_paras(sh, [text])
new.notes_slide.notes_text_frame.text = (
    'Die Plattform ist das Fundament, nicht das Modell. Acht Prinzipien, herstellerneutral; Snowflake nur als Beispiel. '
    'Bezug: Prinzip 3 = die zwei Schichten; 4, 6, 7 = Compliant, Current, Correlated; 8 = wie wir heute messen. '
    'Typische Fehlannahme: «Wir kaufen ein LLM und verbinden es mit unseren Daten.» Ohne kuratierte Rohdaten, '
    'semantische Schicht und durchgängige Governance halluziniert auch das beste Modell — nur schneller. '
    'Überleitung: Die nächste Folie zeigt, wie Schichten, Lebenszyklus und 6 Cs zusammenhängen.')

# ---------- 10. unique shape ids per slide + page numbers ----------
for s in p.slides:
    seen, nid = set(), max((sh.shape_id for sh in all_shapes(s)), default=1) + 1
    for sh in all_shapes(s):
        if sh.shape_id in seen:
            sh._element._nvXxPr.cNvPr.id = nid; nid += 1
        seen.add(sh.shape_id)
renum = 0
for i, s in enumerate(p.slides, 1):
    for sh in s.shapes:
        if sh.has_text_frame and sh.left is not None and abs(sh.left - 11.25 * IN) < 0.1 * IN \
                and abs(sh.top - 7.04 * IN) < 0.1 * IN and sh.width < 2 * IN:
            t = sh.text_frame.text.strip()
            if t == '' or re.fullmatch(r'\d+', t):
                if t != str(i):
                    renum += 1
                set_paras(sh, [str(i)])

p.save(DST)
print('saved', DST, 'slides', len(p.slides), 'renumbered', renum, 'text edits', sum(1 for l in log if l[0] == 'text'))
