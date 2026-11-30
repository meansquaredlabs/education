"""Build the interactive HTML deck from the PowerPoint file.

Usage: python3 slides/build_html.py <deck.pptx> [out.html]

Every shape is placed absolutely on a 16:9 stage; sizes are expressed in
container-query units so the same markup scales for the main view, the
presenter view and the overview grid.
"""
import base64
import html
import json
import sys
from datetime import date
from pathlib import Path

from lxml import etree
from pptx import Presentation
from pptx.enum.shapes import MSO_SHAPE_TYPE, MSO_AUTO_SHAPE_TYPE
from pptx.enum.text import PP_ALIGN

NS = {'a': 'http://schemas.openxmlformats.org/drawingml/2006/main',
      'p': 'http://schemas.openxmlformats.org/presentationml/2006/main',
      'r': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}
EMU_IN = 914400

SRC = Path(sys.argv[1])
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).with_name('HWZ_Seminar_AI_Data_Readiness.html')
prs = Presentation(SRC)
SW, SH = prs.slide_width, prs.slide_height
STAGE_PX = 1280  # reference width used to convert pt -> cqw


def pct_x(v): return f'{v / SW * 100:.3f}%'
def pct_y(v): return f'{v / SH * 100:.3f}%'
def cqw_pt(pt): return f'{pt * 96 / 72 / STAGE_PX * 100:.3f}cqw'
def cqw_emu(v): return f'{v / SW * 100:.3f}cqw'
def esc(t): return html.escape(t, quote=True)


def srgb(el):
    """Return (hex, alpha) for the first solid colour below el, or (None, None)."""
    if el is None:
        return None, None
    c = el.find('.//a:srgbClr', NS)
    if c is None:
        return None, None
    a = c.find('a:alpha', NS)
    alpha = int(a.get('val')) / 100000 if a is not None else 1.0
    return '#' + c.get('val'), alpha


def rgba(hex_, alpha):
    if alpha is None or alpha >= 0.999:
        return hex_
    h = hex_.lstrip('#')
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return f'rgba({r},{g},{b},{alpha:.3f})'


def luminance(hex_):
    h = hex_.lstrip('#')
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def slide_bg(slide):
    for src in (slide, slide.slide_layout, slide.slide_layout.slide_master):
        bg = src._element.cSld.bg
        if bg is not None:
            hex_, _ = srgb(bg)
            if hex_:
                return hex_
    return '#FFFFFF'


def shape_fill(sp_pr):
    if sp_pr is None:
        return None
    sf = sp_pr.find('a:solidFill', NS)
    if sf is None:
        return None
    hex_, alpha = srgb(sf)
    return rgba(hex_, alpha) if hex_ else None


def shape_line(sp_pr):
    if sp_pr is None:
        return None, 0
    ln = sp_pr.find('a:ln', NS)
    if ln is None or ln.find('a:noFill', NS) is not None:
        return None, 0
    hex_, alpha = srgb(ln.find('a:solidFill', NS))
    if not hex_:
        return None, 0
    return rgba(hex_, alpha), int(ln.get('w', '12700'))


class Box:
    """Absolute geometry in slide EMU after group transforms."""
    def __init__(self, x, y, w, h):
        self.x, self.y, self.w, self.h = x, y, w, h


def child_transform(grp):
    xfrm = grp._element.grpSpPr.find('a:xfrm', NS)
    off, ext = xfrm.find('a:off', NS), xfrm.find('a:ext', NS)
    choff, chext = xfrm.find('a:chOff', NS), xfrm.find('a:chExt', NS)
    ox, oy = int(off.get('x')), int(off.get('y'))
    ex, ey = int(ext.get('cx')), int(ext.get('cy'))
    cx, cy = int(choff.get('x')), int(choff.get('y'))
    cex, cey = int(chext.get('cx')) or 1, int(chext.get('cy')) or 1
    sx, sy = ex / cex, ey / cey
    return lambda x, y, w, h: (ox + (x - cx) * sx, oy + (y - cy) * sy, w * sx, h * sy)


def ident(x, y, w, h): return (x, y, w, h)


def run_html(r_el, default_color, slide_part):
    rpr = r_el.find('a:rPr', NS)
    t = ''.join(x.text or '' for x in r_el.findall('a:t', NS))
    if not t:
        return '', None
    st = []
    size = None
    if rpr is not None:
        if rpr.get('sz'):
            size = int(rpr.get('sz')) / 100
            st.append(f'font-size:{cqw_pt(size)}')
        if rpr.get('b') == '1': st.append('font-weight:700')
        if rpr.get('i') == '1': st.append('font-style:italic')
        if rpr.get('u') not in (None, 'none'): st.append('text-decoration:underline')
        latin = rpr.find('a:latin', NS)
        if latin is not None and 'Courier' in (latin.get('typeface') or ''):
            st.append("font-family:ui-monospace,Menlo,'Courier New',monospace")
        spc = rpr.get('spc')
        if spc:
            st.append(f'letter-spacing:{cqw_pt(int(spc) / 100)}')
    hex_, alpha = srgb(rpr.find('a:solidFill', NS) if rpr is not None else None)
    st.append(f'color:{rgba(hex_, alpha) if hex_ else default_color}')
    piece = esc(t).replace('\v', '<br>').replace('\n', '<br>')
    link = rpr.find('a:hlinkClick', NS) if rpr is not None else None
    if link is not None:
        rid = link.get('{%s}id' % NS['r'])
        try:
            href = slide_part.rels[rid].target_ref
        except Exception:
            href = None
        if href and href.startswith(('http://', 'https://', 'mailto:')):
            piece = f'<a href="{esc(href)}" target="_blank" rel="noopener">{piece}</a>'
    return f'<span style="{";".join(st)}">{piece}</span>', size


def para_html(para, default_color, slide_part):
    parts, sizes = [], []
    for child in para._p:
        tag = child.tag.split('}')[1]
        if tag in ('r', 'fld'):
            h, size = run_html(child, default_color, slide_part)
            if h:
                parts.append(h)
                if size: sizes.append(size)
        elif tag == 'br':
            parts.append('<br>')
    align = {PP_ALIGN.CENTER: 'center', PP_ALIGN.RIGHT: 'right', PP_ALIGN.JUSTIFY: 'justify'}.get(para.alignment, 'left')
    ppr = para._p.find('a:pPr', NS)
    end = para._p.find('a:endParaRPr', NS)
    if not sizes and end is not None and end.get('sz'):
        sizes.append(int(end.get('sz')) / 100)
    size = max(sizes) if sizes else 18
    st = [f'text-align:{align}', f'font-size:{cqw_pt(size)}']
    line = 1.2
    if ppr is not None:
        pct = ppr.find('a:lnSpc/a:spcPct', NS)
        if pct is not None:
            line = 1.2 * int(pct.get('val')) / 100000
        pts = ppr.find('a:lnSpc/a:spcPts', NS)
        if pts is not None:
            st.append(f'line-height:{cqw_pt(int(pts.get("val")) / 100)}')
            line = None
        for key, prop in (('a:spcBef', 'margin-top'), ('a:spcAft', 'margin-bottom')):
            sp = ppr.find(f'{key}/a:spcPts', NS)
            if sp is not None and int(sp.get('val')):
                st.append(f'{prop}:{cqw_pt(int(sp.get("val")) / 100)}')
            sp = ppr.find(f'{key}/a:spcPct', NS)
            if sp is not None and int(sp.get('val')):
                st.append(f'{prop}:{size * int(sp.get("val")) / 100000 * 1.2 * 96 / 72 / STAGE_PX * 100:.3f}cqw')
    if line:
        st.append(f'line-height:{line:.3f}')
    inner = ''.join(parts) or '&nbsp;'
    if ppr is not None and ppr.find('a:buChar', NS) is not None:
        inner = '<span class="bu">•</span>' + inner
    return f'<p style="{";".join(st)}">{inner}</p>'


def text_html(sh, default_color, slide_part):
    tf = sh.text_frame
    body = tf._txBody.find('a:bodyPr', NS)
    anchor = (body.get('anchor') if body is not None else None) or 't'
    wrap = (body.get('wrap') if body is not None else None) != 'none'
    ins = {k: int(body.get(k, d)) if body is not None else d
           for k, d in (('lIns', 91440), ('tIns', 45720), ('rIns', 91440), ('bIns', 45720))}
    just = {'t': 'flex-start', 'ctr': 'center', 'b': 'flex-end'}.get(anchor, 'flex-start')
    st = [f'justify-content:{just}',
          f'padding:{cqw_emu(ins["tIns"])} {cqw_emu(ins["rIns"])} {cqw_emu(ins["bIns"])} {cqw_emu(ins["lIns"])}']
    if not wrap:
        st.append('white-space:nowrap')
    paras = ''.join(para_html(p, default_color, slide_part) for p in tf.paragraphs)
    return f'<div class="tx" style="{";".join(st)}">{paras}</div>'


def render(shapes, slide, tf, default_color, out):
    for sh in shapes:
        if sh.shape_type == MSO_SHAPE_TYPE.GROUP:
            inner = child_transform(sh)
            render(sh.shapes, slide, lambda x, y, w, h, i=inner: tf(*i(x, y, w, h)), default_color, out)
            continue
        if sh.left is None or sh.width is None:
            continue
        x, y, w, h = tf(sh.left, sh.top, sh.width, sh.height)
        sp_pr = sh._element.find('p:spPr', NS)
        geo = f'left:{pct_x(x)};top:{pct_y(y)};width:{pct_x(w)};height:{pct_y(h)}'
        rot = getattr(sh, 'rotation', 0) or 0
        if rot:
            geo += f';transform:rotate({rot:.2f}deg)'

        if sh.shape_type in (MSO_SHAPE_TYPE.LINE,) or sh._element.tag.endswith('}cxnSp'):
            color, width = shape_line(sp_pr)
            xfrm = sp_pr.find('a:xfrm', NS) if sp_pr is not None else None
            fh = xfrm is not None and xfrm.get('flipH') == '1'
            fv = xfrm is not None and xfrm.get('flipV') == '1'
            x1, x2 = ('100%', '0') if fh else ('0', '100%')
            y1, y2 = ('100%', '0') if fv else ('0', '100%')
            sw = max(width / SW * STAGE_PX, 1)
            out.append(f'<svg class="ln" style="{geo}" viewBox="0 0 100 100" preserveAspectRatio="none">'
                       f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color or "#94A3B8"}" '
                       f'stroke-width="{sw:.2f}" vector-effect="non-scaling-stroke"/></svg>')
            continue

        if sh.shape_type == MSO_SHAPE_TYPE.PICTURE:
            blob = sh.image.blob
            uri = f'data:{sh.image.content_type};base64,{base64.b64encode(blob).decode()}'
            out.append(f'<img class="pic" style="{geo}" src="{uri}" alt="">')
            continue

        st = [geo]
        fill = shape_fill(sp_pr)
        if fill:
            st.append(f'background:{fill}')
        lcolor, lw = shape_line(sp_pr)
        if lcolor:
            st.append(f'border:{max(lw / SW * 100, 0.06):.3f}cqw solid {lcolor}')
        if sh.shape_type == MSO_SHAPE_TYPE.AUTO_SHAPE:
            try:
                kind = sh.auto_shape_type
            except Exception:
                kind = None
            if kind == MSO_AUTO_SHAPE_TYPE.OVAL:
                st.append('border-radius:50%')
            elif kind == MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE:
                adj = 0.16667
                try:
                    if len(sh.adjustments):
                        adj = sh.adjustments[0]
                except Exception:
                    pass
                st.append(f'border-radius:{cqw_emu(min(w, h) * adj)}')

        txt_color = default_color
        if fill and fill.startswith('#'):
            txt_color = '#FFFFFF' if luminance(fill) < 0.45 else '#1F2937'
        inner = text_html(sh, txt_color, slide.part) if sh.has_text_frame and sh.text_frame.text.strip() else ''
        if not fill and not lcolor and not inner:
            continue
        out.append(f'<div class="sh" style="{";".join(st)}">{inner}</div>')


slides = []
for i, s in enumerate(prs.slides, 1):
    bg = slide_bg(s)
    default_color = '#FFFFFF' if luminance(bg) < 0.45 else '#1F2937'
    out = []
    render(s.shapes, s, ident, default_color, out)
    notes = s.notes_slide.notes_text_frame.text.strip() if s.has_notes_slide else ''
    label = next((sh.text_frame.text.strip() for sh in s.shapes
                  if sh.has_text_frame and sh.text_frame.text.strip()), f'Folie {i}')
    slides.append({'bg': bg, 'html': ''.join(out), 'notes': notes, 'label': label.replace('\n', ' ')[:80]})

slide_divs = '\n'.join(
    f'<section class="slide" id="s{i}" data-n="{i}" aria-label="Folie {i}: {esc(sl["label"])}" '
    f'style="background:{sl["bg"]}"><div class="stage">{sl["html"]}</div></section>'
    for i, sl in enumerate(slides, 1))
notes_json = json.dumps([sl['notes'] for sl in slides], ensure_ascii=False).replace('</', '<\\/')
meta = json.dumps({
    'generated': date.today().isoformat(),
    'intent': 'Interaktive HTML-Version des Foliensatzes «Seminar AI Data Readiness HWZ» zum Präsentieren im Browser',
    'dataSources': [{'type': 'file', 'path': SRC.name}],
    'sections': [{'id': f's{i}', 'title': sl['label']} for i, sl in enumerate(slides, 1)],
    'producerNotes': f'Generiert mit slides/build_html.py aus {SRC.name}. Bei Folienänderungen das Skript neu ausführen.',
}, ensure_ascii=False, indent=1).replace('</', '<\\/')

PAGE = """<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="snowflake-source" content="cortex-agent-authored">
<title>Seminar AI Data Readiness HWZ</title>
<script type="application/json" id="snowflake-report-metadata">
__META__
</script>
<style>
:root { color-scheme: light dark; --chrome: light-dark(#f1f5f9, #0b1120); --ink: light-dark(#1f2937, #e5e7eb);
        --muted: light-dark(#64748b, #94a3b8); --panel: light-dark(#ffffff, #111827); --line: light-dark(#d1d5db, #374151); }
* { box-sizing: border-box; }
html, body { margin: 0; height: 100%; background: var(--chrome); color: var(--ink);
             font-family: Arial, Helvetica, system-ui, sans-serif; overflow: hidden; }
img, svg { max-width: 100%; }
#deck { position: absolute; inset: 0 0 44px 0; display: flex; align-items: center; justify-content: center; }
.slide { display: none; position: relative; aspect-ratio: 16 / 9; width: min(100%, calc((100vh - 44px) * 16 / 9));
         container-type: inline-size; overflow: hidden; box-shadow: 0 4px 24px rgba(0,0,0,.25); }
.slide.cur { display: block; }
.stage { position: absolute; inset: 0; }
.sh, .pic, .ln { position: absolute; }
.sh { display: flex; flex-direction: column; overflow: visible; }
.tx { display: flex; flex-direction: column; width: 100%; height: 100%; overflow-wrap: break-word; }
.tx p { margin: 0; }
.tx a { color: inherit; }
.bu { margin-right: .5em; }
.ln { overflow: visible; }
/* toolbar */
#bar { position: absolute; left: 0; right: 0; bottom: 0; height: 44px; display: flex; gap: 6px; align-items: center;
       justify-content: center; padding: 0 12px; background: var(--panel); border-top: 1px solid var(--line); font-size: 13px; }
#bar button { font: inherit; padding: 5px 10px; border: 1px solid var(--line); border-radius: 6px; background: transparent;
              color: var(--ink); cursor: pointer; }
#bar button[aria-pressed="true"] { border-color: #29b5e8; color: #29b5e8; }
#bar button:focus-visible { outline: 2px solid #29b5e8; outline-offset: 1px; }
#pos { min-width: 70px; text-align: center; color: var(--muted); }
#bar .hint { color: var(--muted); margin-left: 12px; }
@media (max-width: 640px) { #bar .hint { display: none; } #bar button { padding: 5px 7px; } }
/* notes */
#notes { display: none; position: absolute; left: 0; right: 0; bottom: 44px; max-height: 32vh; overflow: auto;
         padding: 14px clamp(16px, 4vw, 32px); background: var(--panel); border-top: 1px solid var(--line);
         font-size: 15px; line-height: 1.5; white-space: pre-wrap; }
body.show-notes #notes { display: block; }
body.show-notes #deck { bottom: calc(44px + 32vh); }
body.show-notes .slide { width: min(100%, calc((68vh - 44px) * 16 / 9)); }
/* presenter */
body.presenter #deck { inset: 0 0 44px 0; display: grid; grid-template-columns: 62fr 38fr; grid-template-rows: auto 1fr;
                       gap: 16px; padding: 16px; align-items: start; justify-content: stretch; }
body.presenter .slide.cur { grid-column: 1; grid-row: 1 / span 2; width: 100%; }
body.presenter .slide.nxt { display: block; grid-column: 2; grid-row: 1; width: 100%; opacity: .9; }
body.presenter #pnotes { display: block; grid-column: 2; grid-row: 2; overflow: auto; height: 100%; padding: 12px 14px;
                         background: var(--panel); border: 1px solid var(--line); border-radius: 8px; font-size: 16px;
                         line-height: 1.5; white-space: pre-wrap; }
#pnotes { display: none; }
#ptime { font-variant-numeric: tabular-nums; color: var(--muted); display: none; }
body.presenter #ptime { display: inline; }
body.presenter #notes { display: none; }
@media (max-width: 800px) { body.presenter #deck { grid-template-columns: 1fr; grid-template-rows: auto auto 1fr; overflow: auto; }
  body.presenter .slide.cur { grid-row: 1; } body.presenter .slide.nxt { grid-column: 1; grid-row: 2; }
  body.presenter #pnotes { grid-column: 1; grid-row: 3; } }
/* overview */
body.overview { overflow: auto; }
body.overview #deck { position: static; display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 14px;
                      padding: 16px 16px 60px; align-items: start; }
body.overview .slide { display: block; width: 100%; cursor: pointer; box-shadow: 0 1px 4px rgba(0,0,0,.2); }
body.overview .slide.cur { outline: 3px solid #29b5e8; }
body.overview .slide::after { content: attr(data-n); position: absolute; right: 4px; bottom: 4px; font-size: 11px;
                              padding: 1px 6px; border-radius: 4px; background: rgba(0,0,0,.6); color: #fff; }
body.overview #bar { position: fixed; }
body.overview #notes, body.overview #pnotes { display: none !important; }
</style>
</head>
<body>
<main id="deck">
__SLIDES__
<aside id="pnotes" aria-label="Sprechernotizen"></aside>
</main>
<aside id="notes" aria-label="Sprechernotizen"></aside>
<nav id="bar" aria-label="Foliensteuerung">
  <button type="button" id="prev" aria-label="Vorherige Folie">←</button>
  <span id="pos" role="status" aria-live="polite"></span>
  <button type="button" id="next" aria-label="Nächste Folie">→</button>
  <button type="button" id="bn" aria-pressed="false" title="Notizen (N)">Notizen</button>
  <button type="button" id="bp" aria-pressed="false" title="Presenter (P)">Presenter</button>
  <button type="button" id="bo" aria-pressed="false" title="Übersicht (O)">Übersicht</button>
  <button type="button" id="bf" title="Vollbild (F)">Vollbild</button>
  <span id="ptime"></span>
  <span class="hint">← → · N · P · O · F</span>
</nav>
<script id="notes-data" type="application/json">__NOTES__</script>
<script>
(function () {
  const slides = Array.from(document.querySelectorAll('.slide'));
  const notes = JSON.parse(document.getElementById('notes-data').textContent);
  const body = document.body;
  const pos = document.getElementById('pos');
  const notesEl = document.getElementById('notes');
  const pnotes = document.getElementById('pnotes');
  const ptime = document.getElementById('ptime');
  let cur = 0;
  let started = null;

  function fromHash() {
    const m = /^#(\\d+)$/.exec(window.location.hash);
    return m ? Math.min(Math.max(parseInt(m[1], 10) - 1, 0), slides.length - 1) : 0;
  }
  function show(i) {
    cur = Math.min(Math.max(i, 0), slides.length - 1);
    slides.forEach(function (s, k) {
      s.classList.toggle('cur', k === cur);
      s.classList.toggle('nxt', k === cur + 1);
    });
    pos.textContent = (cur + 1) + ' / ' + slides.length;
    const n = notes[cur] || '(keine Notizen)';
    notesEl.textContent = n;
    pnotes.textContent = n;
    if (window.location.hash !== '#' + (cur + 1)) history.replaceState(null, '', '#' + (cur + 1));
    if (body.classList.contains('overview')) slides[cur].scrollIntoView({ block: 'nearest' });
  }
  function toggle(cls, btn) {
    const on = body.classList.toggle(cls);
    if (btn) btn.setAttribute('aria-pressed', String(on));
    return on;
  }
  function presenter() {
    if (toggle('presenter', document.getElementById('bp'))) {
      if (!started) started = Date.now();
    }
  }
  function overview() { toggle('overview', document.getElementById('bo')); show(cur); }
  function fullscreen() {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  }
  setInterval(function () {
    if (!started) return;
    const s = Math.floor((Date.now() - started) / 1000);
    ptime.textContent = String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0');
  }, 1000);

  document.getElementById('prev').addEventListener('click', function () { show(cur - 1); });
  document.getElementById('next').addEventListener('click', function () { show(cur + 1); });
  document.getElementById('bn').addEventListener('click', function () { toggle('show-notes', this); });
  document.getElementById('bp').addEventListener('click', presenter);
  document.getElementById('bo').addEventListener('click', overview);
  document.getElementById('bf').addEventListener('click', fullscreen);
  slides.forEach(function (s, k) {
    s.addEventListener('click', function (e) {
      if (e.target.closest('a')) return;
      if (body.classList.contains('overview')) { body.classList.remove('overview');
        document.getElementById('bo').setAttribute('aria-pressed', 'false'); show(k); }
    });
  });
  document.addEventListener('keydown', function (e) {
    if (e.altKey || e.ctrlKey || e.metaKey) return;
    const k = e.key;
    if (k === 'ArrowRight' || k === 'PageDown' || k === ' ') { e.preventDefault(); show(cur + 1); }
    else if (k === 'ArrowLeft' || k === 'PageUp') { e.preventDefault(); show(cur - 1); }
    else if (k === 'Home') show(0);
    else if (k === 'End') show(slides.length - 1);
    else if (k === 'n' || k === 'N') toggle('show-notes', document.getElementById('bn'));
    else if (k === 'p' || k === 'P') presenter();
    else if (k === 'o' || k === 'O' || (k === 'Escape' && body.classList.contains('overview'))) overview();
    else if (k === 'f' || k === 'F') fullscreen();
  });
  let tx = null;
  document.getElementById('deck').addEventListener('touchstart', function (e) { tx = e.touches[0].clientX; }, { passive: true });
  document.getElementById('deck').addEventListener('touchend', function (e) {
    if (tx === null || body.classList.contains('overview')) return;
    const dx = e.changedTouches[0].clientX - tx;
    if (Math.abs(dx) > 50) show(cur + (dx < 0 ? 1 : -1));
    tx = null;
  });
  window.addEventListener('hashchange', function () { show(fromHash()); });
  show(fromHash());
})();
</script>
</body>
</html>
"""

page = PAGE.replace('__META__', meta).replace('__SLIDES__', slide_divs).replace('__NOTES__', notes_json)
OUT.write_text(page, encoding='utf-8')
print(f'wrote {OUT} ({len(slides)} slides, {len(page) // 1024} KB)')
