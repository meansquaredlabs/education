"""Rebuild slide 46 of v28 (yellow note: pipelines / Dynamic Tables raw -> gold).

Usage: python3 slides/patch_v28_pipelines.py <deck.pptx>
Edits the deck in place. Layout follows the neighbouring Block 2 slides
(kicker, action title, cards with blue accent, dark Merksatz bar).
"""
import copy
import sys

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Emu, Pt

SLIDE_NO = 46
REF_SLIDE_NO = 45  # copy footer + slide number from here

BLUE = RGBColor(0x1E, 0x40, 0xAF)
ACCENT = RGBColor(0x25, 0x63, 0xEB)
DARK = RGBColor(0x1F, 0x29, 0x37)
GREY = RGBColor(0x4B, 0x55, 0x63)
CARD = RGBColor(0xF1, 0xF5, 0xF9)
NAVY = RGBColor(0x1E, 0x3A, 0x8A)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)

LEFT = 594360
WIDTH = 10972800

STAGES = [
    ("RAW", "Raw data", "Loaded as delivered from source systems. Nothing changed, everything traceable."),
    ("CLEANED", "Cleaned data", "Types, duplicates, missing values and keys fixed. Checked with data quality rules."),
    ("GOLD", "Consumable tables", "Joined and aggregated for business questions. This is what BI and AI query."),
]

NOTES = (
    "Before we talk about semantics: where do the good tables from question 1 come from? "
    "From a pipeline that refines data in stages. Raw: data lands as delivered, unchanged, so we can always "
    "trace back to the source. Cleaned: data types, duplicates, missing values and keys are fixed and checked "
    "with quality rules (Clean). Gold: tables shaped for business questions, joined and aggregated. These are "
    "the consumption-ready tables BI and AI work on. "
    "On Snowflake, Dynamic Tables are the simple way to build these steps. You describe the result as a query "
    "and say how fresh it must be (target lag, e.g. 1 hour). Snowflake refreshes the table automatically, "
    "incrementally where possible, and chains dependent tables. No separate scheduling or orchestration code. "
    "That makes freshness a property of the infrastructure, not a convention (Current), and each step stays "
    "traceable from source to gold (Correlated). "
    "Next: the gold tables exist. Now the AI has to understand them: the semantic layer."
)


def textbox(slide, left, top, width, height, runs, align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP):
    """runs: list of paragraphs, each a (text, size_pt, bold, color)."""
    tb = slide.shapes.add_textbox(Emu(left), Emu(top), Emu(width), Emu(height))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    for i, (text, size, bold, color) in enumerate(runs):
        para = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        para.alignment = align
        if i > 0:
            para.space_before = Pt(6)
        r = para.add_run()
        r.text = text
        r.font.name = "Arial"
        r.font.size = Pt(size)
        r.font.bold = bold
        r.font.color.rgb = color
    return tb


def rect(slide, left, top, width, height, color, shape=MSO_SHAPE.RECTANGLE):
    s = slide.shapes.add_shape(shape, Emu(left), Emu(top), Emu(width), Emu(height))
    s.fill.solid()
    s.fill.fore_color.rgb = color
    s.line.fill.background()
    s.shadow.inherit = False
    return s


def main(path):
    prs = Presentation(path)
    slide = prs.slides[SLIDE_NO - 1]
    ref = prs.slides[REF_SLIDE_NO - 1]

    # Clear the slide (empty title placeholder + yellow note).
    for sh in list(slide.shapes):
        sh._element.getparent().remove(sh._element)

    textbox(slide, LEFT, 274320, WIDTH, 274320, [("BLOCK 2  ·  PIPELINES", 12, True, BLUE)])
    textbox(slide, LEFT, 566928, WIDTH, 713232,
            [("Pipelines turn raw data into the tables AI can use.", 28, True, DARK)])

    # Three stage cards with arrows in between.
    card_w, gap, top, card_h = 3200400, 685800, 1600200, 2286000
    for i, (label, head, body) in enumerate(STAGES):
        x = LEFT + i * (card_w + gap)
        rect(slide, x, top, card_w, card_h, CARD)
        rect(slide, x, top, card_w, 63500, ACCENT)
        textbox(slide, x + 228600, top + 228600, card_w - 457200, card_h - 342900, [
            (f"{i + 1}  ·  {label}", 12, True, BLUE),
            (head, 20, True, DARK),
            (body, 14, False, GREY),
        ])
        if i < len(STAGES) - 1:
            arrow = rect(slide, x + card_w + 137160, top + card_h // 2 - 228600, gap - 274320, 457200,
                         ACCENT, MSO_SHAPE.RIGHT_ARROW)
            arrow.name = f"Pfeil {i + 1}"

    # Dynamic Tables band.
    band_top = 4114800
    rect(slide, LEFT, band_top, WIDTH, 914400, CARD)
    rect(slide, LEFT, band_top, 63500, 914400, ACCENT)
    textbox(slide, LEFT + 228600, band_top + 91440, WIDTH - 457200, 777240, [
        ("On Snowflake: Dynamic Tables", 14, True, BLUE),
        ("Describe each step as a query plus a target freshness. Snowflake refreshes and chains the steps "
         "automatically. No scheduling code.", 16, False, DARK),
    ], anchor=MSO_ANCHOR.MIDDLE)

    bar = rect(slide, LEFT, 5212080, WIDTH, 711220, NAVY)
    tf = bar.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = Emu(228600)
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.LEFT
    r = p.add_run()
    r.text = "Gold tables are question 1. Fresh by infrastructure (Current), traceable to the source (Correlated)."
    r.font.name, r.font.size, r.font.bold, r.font.color.rgb = "Arial", Pt(16), True, WHITE

    # Footer and slide number, copied from the reference slide with fresh shape ids.
    next_id = max(int(e.get("id")) for e in slide.shapes._spTree.iter() if e.tag.endswith("}cNvPr")) + 1
    for sh in ref.shapes:
        if sh.has_text_frame and sh.top > 6400000:
            el = copy.deepcopy(sh._element)
            cnv = next(e for e in el.iter() if e.tag.endswith("}cNvPr"))
            cnv.set("id", str(next_id))
            next_id += 1
            slide.shapes._spTree.append(el)
    for sh in slide.shapes:
        if sh.has_text_frame and sh.top > 6400000 and sh.left > 10000000:
            # The number may be a run or a slide-number field (a:fld); set its cached text.
            for t in sh._element.iter():
                if t.tag.endswith("}t") and t.text and t.text.strip().isdigit():
                    t.text = str(SLIDE_NO)

    slide.notes_slide.notes_text_frame.text = NOTES
    prs.save(path)
    print("slide", SLIDE_NO, "rebuilt:", len(slide.shapes), "shapes")


if __name__ == "__main__":
    main(sys.argv[1])
