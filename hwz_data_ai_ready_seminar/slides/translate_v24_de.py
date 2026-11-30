"""Extract / apply German translations for HWZ deck, run by run (keeps formatting).

extract: python3 translate_v24_de.py extract deck.pptx out.json
apply:   python3 translate_v24_de.py apply deck.pptx extracted.json de_a.json [de_b.json ...]
Paragraphs are addressed as slide/shape-path/paragraph; translations give one string per run.
"""
import json, re, sys
from pptx import Presentation

EN = re.compile(r"\b(the|and|with|for|your|of|to|is|are|from|into|our|we|you|how|what|why|on|by|in|it|a|an|can|not|all|per|each|data|agent|agents|layer|build|run|runs|create|test|testing|review|release|question|questions)\b", re.I)

def paragraphs(slide):
    def walk(shapes, path):
        for sh in shapes:
            p = f"{path}/{sh.shape_id}"
            if sh.shape_type == 6:
                yield from walk(sh.shapes, p)
            elif getattr(sh, "has_table", False) and sh.has_table:
                for ri, row in enumerate(sh.table.rows):
                    for ci, cell in enumerate(row.cells):
                        for pi, para in enumerate(cell.text_frame.paragraphs):
                            yield f"{p}/t{ri}.{ci}/{pi}", para
            elif sh.has_text_frame:
                for pi, para in enumerate(sh.text_frame.paragraphs):
                    yield f"{p}/{pi}", para
    yield from walk(slide.shapes, "")

def extract(deck, out, full_slides=""):
    """full_slides: comma list of slides whose every paragraph is extracted."""
    full = {int(x) for x in full_slides.split(",") if x}
    p = Presentation(deck)
    items = []
    for i, s in enumerate(p.slides, 1):
        if s._element.get("show") == "0":
            continue
        for key, para in paragraphs(s):
            text = "".join(r.text for r in para.runs)
            if text.strip() and "Snowflake Inc." not in text and (i in full or EN.search(text)):
                items.append({"slide": i, "key": key, "runs": [r.text for r in para.runs]})
        notes = s.notes_slide.notes_text_frame.text if s.has_notes_slide else ""
        if len(EN.findall(notes)) >= 4:
            items.append({"slide": i, "key": "notes", "text": notes})
    with open(out, "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in items) + "\n]\n")
    print(len(items), "items")

def apply(deck, src, *de_files):
    """src: extracted JSON; de_files: {index: runs | notes text | "__DELETE__"}."""
    items = json.load(open(src))
    de = {}
    for f in de_files:
        de.update({int(k): v for k, v in json.load(open(f)).items()})
    p = Presentation(deck)
    done = 0
    for n, it in sorted(de.items()):
        it = dict(items[n], de=it)
        s = p.slides[it["slide"] - 1]
        if it["key"] == "notes":
            s.notes_slide.notes_text_frame.text = it["de"]
            done += 1
            continue
        para = dict(paragraphs(s))[it["key"]]
        runs, de_runs = para.runs, it["de"]
        assert [r.text for r in runs] == it["runs"], ("source changed", it["slide"], it["key"])
        if de_runs == "__DELETE__":
            sid = int(it["key"].split("/")[1])
            sh = next(x for x in s.shapes if x.shape_id == sid)
            assert sh.text_frame.text.strip() == "".join(it["runs"]).strip()
            sh._element.getparent().remove(sh._element)
            done += 1
            continue
        if isinstance(de_runs, str):
            de_runs = [de_runs] + [""] * (len(runs) - 1)
        assert len(de_runs) == len(runs), (it["slide"], it["key"])
        for r, t in zip(runs, de_runs):
            r.text = t
        done += 1
    p.save(deck)
    print(done, "applied")

if __name__ == "__main__":
    {"extract": extract, "apply": apply}[sys.argv[1]](*sys.argv[2:])
