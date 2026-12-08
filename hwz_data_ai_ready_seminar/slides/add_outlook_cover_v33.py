"""v32 -> v33: add a section cover «Outlook» before the Q&A block cover (Block 4).

Clones the Block 4 cover (same layout, shapes and notes structure) and recolours it teal.
"""
import copy
import sys
from pptx import Presentation

SRC = sys.argv[1] if len(sys.argv) > 1 else 'HWZ_Seminar_AI_Data_Readiness_v32.pptx'
DST = sys.argv[2] if len(sys.argv) > 2 else 'HWZ_Seminar_AI_Data_Readiness_v33.pptx'

# Block 4 palette -> teal
COLOURS = {
    'B85D18': '0F766E', '9B4708': '115E59',  # background gradient
    '944407': '0B4F4A',                      # header/footer band
    'B45309': '0F766E',                      # pill text
    'F2E0D3': 'CCFBF1',                      # subtitle / footer text
}
TEXT = {
    'Block 4  ·  16:30–17:00': 'Outlook',
    'BLOCK 4  ·  16:30–17:00': 'OUTLOOK  ·  WHAT’S NEXT',
    'Q&A': 'Outlook: what’s to come',
    'Outlook, blueprint and your questions.': 'Where data, AI and agents are heading next.',
}
NOTES = ('Section cover: Outlook. Short transition before Q&A: we leave today’s hands-on work '
         'and look at what is coming next for data platforms, AI and agents.')

prs = Presentation(SRC)
slides = list(prs.slides)
src = next(s for s in slides
           if any(sh.has_text_frame and sh.text_frame.text == 'Q&A' for sh in s.shapes))
src_idx = slides.index(src)

new = prs.slides.add_slide(src.slide_layout)
for sh in list(new.shapes):
    sh._element.getparent().remove(sh._element)
new_csld = new._element.cSld
old_csld = src._element.cSld
new._element.replace(new_csld, copy.deepcopy(old_csld))

xml = new._element
for el in xml.iter('{http://schemas.openxmlformats.org/drawingml/2006/main}srgbClr'):
    v = el.get('val').upper()
    if v in COLOURS:
        el.set('val', COLOURS[v])
A = '{http://schemas.openxmlformats.org/drawingml/2006/main}'
for p_el in xml.iter(A + 'p'):
    runs = p_el.findall(A + 'r/' + A + 't')
    key = ''.join(t.text or '' for t in runs).strip()
    if key in TEXT:
        runs[0].text = TEXT[key]
        for t in runs[1:]:
            t.text = ''
new.notes_slide.notes_text_frame.text = NOTES

# move the new slide directly before the Q&A cover
ids = prs.slides._sldIdLst
new_id = ids[-1]
ids.remove(new_id)
ids.insert(src_idx, new_id)

prs.save(DST)
print('inserted at slide', src_idx + 1, '->', DST)
