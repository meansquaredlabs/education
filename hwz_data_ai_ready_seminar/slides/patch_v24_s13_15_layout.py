import sys
from pptx import Presentation
from pptx.opc.constants import RELATIONSHIP_TYPE as RT

# Follow-up to patch_v24_s13_15.py: put slides 13-15 on the same layout as slide 16
# so the title font/size and plain background match the rest of the deck.
p = Presentation(sys.argv[1])
ref_layout = p.slides[15].slide_layout.part
titles = {12: "Eine Plattform, voll interoperabel",
          13: "Neue Wirtschaftlichkeit für sicheres Wachstum",
          14: "Multimodale Daten mit Kontext, in Echtzeit"}
for idx, title in titles.items():
    s = p.slides[idx]
    for rel in s.part.rels.values():
        if rel.reltype == RT.SLIDE_LAYOUT:
            rel._target = ref_layout
    t = s.shapes.title
    paras = t.text_frame.paragraphs
    for para in paras[1:]:
        para._p.getparent().remove(para._p)
    runs = paras[0].runs
    runs[0].text = title
    for r in runs[1:]:
        r._r.getparent().remove(r._r)
p.save(sys.argv[1])
print("ok")
