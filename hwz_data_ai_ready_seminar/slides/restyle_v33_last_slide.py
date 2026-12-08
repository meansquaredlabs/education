"""Rebuild the last slide (continuous AI-readiness / DMFs) of v32 for legibility -> v33.

Same content and palette; clean grid, larger type, separate bullets. Speaker notes untouched.
"""
import sys
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR

SRC = sys.argv[1] if len(sys.argv) > 1 else 'HWZ_Seminar_AI_Data_Readiness_v32.pptx'
DST = sys.argv[2] if len(sys.argv) > 2 else 'HWZ_Seminar_AI_Data_Readiness_v33.pptx'

NAVY, BLUE_D, BLUE, INK = '0F2557', '1E40AF', '2563EB', '111827'
PALE, PALE2, GREY, MUTED, CARD = 'DBEAFE', '93C5FD', '374151', '6B7280', 'F8FAFC'


def rgb(h):
    return RGBColor.from_string(h)


def box(sl, shape, x, y, w, h, fill, line=None):
    s = sl.shapes.add_shape(shape, Inches(x), Inches(y), Inches(w), Inches(h))
    s.fill.solid()
    s.fill.fore_color.rgb = rgb(fill)
    if line:
        s.line.color.rgb = rgb(line)
        s.line.width = Pt(0.75)
    else:
        s.line.fill.background()
    s.shadow.inherit = False
    if shape == MSO_SHAPE.ROUNDED_RECTANGLE:
        s.adjustments[0] = 0.08
    return s


def text(sl, x, y, w, h, paras, anchor=MSO_ANCHOR.TOP, align=PP_ALIGN.LEFT):
    """paras: list of (text, size, bold, color, space_before_pt)."""
    tb = sl.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    for m in ('margin_left', 'margin_right', 'margin_top', 'margin_bottom'):
        setattr(tf, m, 0)
    for i, (t, size, bold, color, before) in enumerate(paras):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.space_before = Pt(before)
        r = p.add_run()
        r.text = t
        r.font.size = Pt(size)
        r.font.bold = bold
        r.font.color.rgb = rgb(color)
    return tb


prs = Presentation(SRC)
sl = prs.slides[len(prs.slides) - 1]
for sh in list(sl.shapes):
    sh._element.getparent().remove(sh._element)

# Header
text(sl, 0.6, 0.35, 12.1, 0.3,
     [('CONTINUOUS AI-READINESS  ·  6 CS + DATA METRIC FUNCTIONS (DMFS)', 12, True, BLUE, 0)])
text(sl, 0.6, 0.68, 12.1, 0.55,
     [('Getting AI-ready is a start — DMFs keep it that way', 28, True, INK, 0)])

# Four-step loop
steps = [
    (NAVY, 'DIAGNOSE', '6-C Assessment',
     'Run /ai-ready-6c to find gaps across data, metadata & governance.'),
    (BLUE_D, 'BUILD & GOVERN', 'Pipeline & Model',
     'Add comments & keys, tag PII + mask it; build GOLD_ORDERS + Semantic View.'),
    (BLUE, 'MONITOR 24/7', 'Automated Checks',
     'DMFs check freshness, nulls & duplicates; new PII is tagged automatically.'),
    (INK, 'DETECT & ACT', 'Alerts & Lineage',
     'Inspect failed rows, trace affected agents, feed back into the 6 Cs.'),
]
x0, y0, w, h, gap = 0.6, 1.45, 2.8, 2.0, 0.3
for i, (fill, label, head, body) in enumerate(steps):
    x = x0 + i * (w + gap)
    box(sl, MSO_SHAPE.ROUNDED_RECTANGLE, x, y0, w, h, fill)
    text(sl, x + 0.22, y0 + 0.2, w - 0.44, h - 0.4, [
        (f'{i + 1}  ·  {label}', 11, True, PALE2 if fill != BLUE else PALE, 0),
        (head, 17, True, 'FFFFFF', 4),
        (body, 13, False, 'FFFFFF', 8),
    ])
    if i < len(steps) - 1:
        box(sl, MSO_SHAPE.CHEVRON, x + w + 0.07, y0 + h / 2 - 0.15, 0.16, 0.3, PALE2)

# Loop banner
box(sl, MSO_SHAPE.ROUNDED_RECTANGLE, 0.6, 3.62, 12.1, 0.5, PALE)
text(sl, 0.85, 3.62, 11.6, 0.5,
     [('↻  Continuous loop: new sources, schema drift or agent eval failures trigger a targeted 6-C review',
       13, True, NAVY, 0)], anchor=MSO_ANCHOR.MIDDLE, align=PP_ALIGN.CENTER)

# Two comparison panels
panels = [
    (NAVY, '6-C SKILLS  ·  BROAD & PERIODIC', 'Full readiness check of all 6 Cs', [
        'Data, meaning & governance — incl. Contextual, Compliant, Correlated',
        'Use at onboarding, before launching a new agent, or quarterly',
    ]),
    (BLUE, 'DMFS + AUTO-CLASSIFICATION  ·  CONTINUOUS', 'Always-on: Clean, Current & Compliant', [
        'DMFs catch nulls, duplicates & stale loads before an agent answers',
        'Auto-classification tags new sensitive columns',
        'Tag-based masking protects them immediately',
    ]),
]
py, pw, ph = 4.37, 5.95, 2.45
for i, (accent, label, head, bullets) in enumerate(panels):
    x = 0.6 + i * (pw + 0.2)
    box(sl, MSO_SHAPE.RECTANGLE, x, py, pw, ph, CARD, line='E5E7EB')
    box(sl, MSO_SHAPE.RECTANGLE, x, py, 0.09, ph, accent)
    text(sl, x + 0.35, py + 0.22, pw - 0.6, ph - 0.4, [
        (label, 11, True, accent, 0),
        (head, 17, True, INK, 4),
    ] + [('•  ' + b, 14, False, GREY, 8) for b in bullets])

# Footnote
text(sl, 0.6, 6.98, 12.1, 0.3,
     [('Note: scheduled DMFs and automatic sensitive data classification require Enterprise Edition or higher; shown here conceptually.',
       11, False, MUTED, 0)])

# Speaker notes: add the tagging point once
NOTE_ADD = ('\n\nTagging (Compliant): in the lab you tag EMAIL/PHONE as PII and mask them by hand (step 2). '
            'In production, automatic sensitive data classification does this continuously: new sensitive columns '
            'get tagged, and tag-based masking protects them before an agent can read them.')
tf = sl.notes_slide.notes_text_frame
if 'Tagging (Compliant)' not in tf.text:
    tf.text = tf.text + NOTE_ADD

prs.save(DST)
print('saved', DST)
