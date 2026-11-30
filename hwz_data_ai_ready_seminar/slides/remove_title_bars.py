import sys
from pptx import Presentation
from pptx.util import Emu

# Remove the small accent bar at the left edge next to slide titles (slides and layouts).
p = Presentation(sys.argv[1])
apply = len(sys.argv) > 2 and sys.argv[2] == "--apply"

def is_bar(sh):
    return (sh.shape_type in (1, 5) and sh.left is not None and sh.left <= Emu(20000)
            and sh.width <= Emu(320000) and Emu(150000) <= sh.height <= Emu(1300000)
            and sh.top <= Emu(1300000)
            and not (sh.has_text_frame and sh.text_frame.text.strip()))

def scan(label, shapes):
    hits = [sh for sh in shapes if is_bar(sh)]
    for sh in hits:
        print(label, sh.shape_id, sh.name, sh.left, sh.top, sh.width, sh.height)
        if apply:
            sh._element.getparent().remove(sh._element)
    return len(hits)

n = 0
for i, s in enumerate(p.slides, 1):
    n += scan(f"slide {i}", s.shapes)
for m in p.slide_masters:
    n += scan("master", m.shapes)
    for l in m.slide_layouts:
        n += scan(f"layout {l.name}", l.shapes)
print("total", n)
if apply:
    p.save(sys.argv[1])
