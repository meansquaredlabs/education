import copy, sys
from pptx import Presentation
from pptx.enum.dml import MSO_THEME_COLOR
from pptx.dml.color import RGBColor

SRC = DST = sys.argv[1]
p = Presentation(SRC)
ref = p.slides[15]  # slide 16: theme reference (title position, accent bar, footer)
ref_title = next(s for s in ref.shapes if s.shape_id == 1797)
ref_bar = next(s for s in ref.shapes if s.shape_id == 1796)

T = {
    12: dict(
        panel=1747, icon=[1752], label=1751, title=1750, footer=1749,
        title_lines=["Eine Plattform mit voller Interoperabilität"],
        label_text="Eine vernetzte Plattform",
        boxes={
            1755: ["Alle Daten nativ verbinden", "OLTP, SaaS, Streaming und unstrukturierte Daten auf einer einzigen Plattform"],
            1756: ["Auf offenen Standards aufbauen", "Wie Apache Spark™, Iceberg und NiFi – mit einer Engine und einheitlicher Governance"],
            1757: ["Mit einem breiten Ökosystem erweitern", "Über den Snowflake Marketplace und Partner wie Matillion, Informatica und weitere"],
        },
        notes=(
            "Wir haben gesehen: Silos aufzulösen ist der erste Schritt zu einem AI-ready Fundament. "
            "Snowflake setzt das mit einer vernetzten, voll interoperablen Plattform um.\n\n"
            "Eine Plattform für alle Daten: OLTP, SaaS, Streaming, strukturierte und unstrukturierte Daten "
            "werden nativ an einem Ort verbunden. Ihr müsst Daten nicht verschieben oder kopieren, um darauf zuzugreifen.\n\n"
            "Offene Standards: Wer ein Lakehouse baut, kann das mit Apache Iceberg™ tun. Das ermöglicht eine offene "
            "Architektur und Interoperabilität mit Werkzeugen wie Apache Spark™ und NiFi – alles auf einer elastischen Engine. "
            "Mit dem Horizon Catalog ist die Governance durchgängig; es entstehen keine isolierten Lücken in Richtlinien und Kontrollen.\n\n"
            "Breites Ökosystem: Über den Snowflake Marketplace verbindet ihr euch nahtlos mit Partnern wie Matillion, Fivetran, dbt und vielen weiteren.\n\n"
            "Das ist das Gegenmittel gegen Datensilos: eine einzige, gesteuerte Plattform, die eure Daten sofort für KI zugänglich macht."
        ),
    ),
    13: dict(
        panel=1762, icon=[1771], label=1772, title=1773, footer=1764,
        title_lines=["Neue Wirtschaftlichkeit:", "sicher skalieren"],
        label_text="Effizienz durch Skalierung",
        boxes={
            1767: ["Keine Datenkopien", "Unnötige Pipelines und Datenduplikate vermeiden – dank Zero-Copy Sharing"],
            1768: ["Zuverlässige, anpassungsfähige Pipelines", "Nahtlos skalieren mit Multi-Cluster- und kosteneffizienten Serverless-Funktionen"],
            1769: ["Laufende Optimierung und Planbarkeit", "Eingebaute Verbesserungen von Engine und Plattform senken die Kosten"],
        },
        footnote=(1770, "* Vollständige Einführung für alle Kunden im Dezember 2025"),
        notes=(
            "Die zweite Säule des AI-ready Fundaments ist Effizienz durch Skalierung – so wird aus «zu teuer» effizientes Wachstum.\n\n"
            "Snowflake vermeidet unnötige Kosten, weil es nur eine Kopie der Daten gibt, in manchen Fällen sogar Zero-Copy. "
            "Mit Zero-Copy Sharing und Integration baut ihr weniger Pipelines und vermeidet «Datensteuern».\n\n"
            "Zuverlässige, anpassungsfähige Pipelines: Multi-Cluster Warehouses skalieren sofort bei erwarteten und unerwarteten Lastspitzen – ohne Überprovisionierung.\n\n"
            "Laufende Optimierung und Planbarkeit: Snowflake gibt Verbesserungen an Engine und Plattform direkt weiter, "
            "zum Beispiel über 50 % bessere Wirtschaftlichkeit, die einige Kunden mit neuen Optimierungen bei Snowpipe sehen.\n\n"
            "So könnt ihr eure KI-Vorhaben mit Zuversicht skalieren – auf Effizienz ausgelegt."
        ),
    ),
    14: dict(
        panel=1778, icon=[1782], label=1783, title=1781, footer=1780,
        title_lines=["Kontextreiche, multimodale Daten", "in Echtzeit"],
        label_text="Einfache Nutzung",
        boxes={
            1786: ["Multimodal AI-ready", "Aufbereitung unstrukturierter Daten mit Openflow automatisieren und eingebaute LLMs nutzen"],
            1787: ["Kontextreiche Intelligenz nahezu in Echtzeit", "Bidirektionale Datenflüsse nahezu in Echtzeit, angereichert mit Business-Semantik und Anwendungskontext"],
            1788: ["Effizienz ohne Betriebsaufwand", "Entwickeln, testen und bereitstellen auf einer vollständig verwalteten Plattform"],
        },
        notes=(
            "Die dritte Säule ist einfache Nutzung: Wir reduzieren die neue Komplexität, die KI mit sich bringt.\n\n"
            "Multimodal AI-ready: Mit Openflow automatisiert ihr die Aufbereitung unstrukturierter Daten wie Dokumente und Bilder "
            "und nutzt dafür eingebaute LLMs direkt auf der Plattform.\n\n"
            "Kontextreiche Intelligenz nahezu in Echtzeit: Daten fliessen bidirektional und zeitnah, angereichert mit Business-Semantik "
            "und Anwendungskontext – genau das, was ein KI-Agent braucht, um richtig zu antworten.\n\n"
            "Effizienz ohne Betriebsaufwand: Entwickeln, testen und bereitstellen auf einer vollständig verwalteten Plattform – keine Infrastruktur, die ihr selbst betreiben müsst."
        ),
    ),
}

def by_id(slide, sid):
    return next(s for s in slide.shapes if s.shape_id == sid)

def set_runs(para, text):
    runs = para.runs
    runs[0].text = text
    for r in runs[1:]:
        r._r.getparent().remove(r._r)

for idx, c in T.items():
    s = p.slides[idx]
    # 1. remove blue panel
    panel = by_id(s, c["panel"])
    panel._element.getparent().remove(panel._element)
    # 2. icon + label in accent colour on white
    for iid in c["icon"]:
        by_id(s, iid).fill.fore_color.theme_color = MSO_THEME_COLOR.ACCENT_1
    lab = by_id(s, c["label"])
    set_runs(lab.text_frame.paragraphs[0], c["label_text"])
    lab.text_frame.paragraphs[0].runs[0].font.color.theme_color = MSO_THEME_COLOR.ACCENT_1
    # 3. title: standard top-left position like other slides + accent bar
    t = by_id(s, c["title"])
    t.left, t.top, t.width, t.height = ref_title.left, ref_title.top, ref_title.width, ref_title.height
    paras = t.text_frame.paragraphs
    for i, para in enumerate(paras):
        if i < len(c["title_lines"]):
            set_runs(para, c["title_lines"][i])
        else:
            para._p.getparent().remove(para._p)
    s.shapes._spTree.insert(2, copy.deepcopy(ref_bar._element))
    # 4. footer readable on white, same as reference slide
    f = by_id(s, c["footer"])
    fp = f.text_frame.paragraphs[0]
    set_runs(fp, "© 2026 Snowflake Inc. All Rights Reserved")
    fp.runs[0].font.color.rgb = RGBColor(0x92, 0x92, 0x92)
    # 5. content boxes
    for bid, (head, body) in c["boxes"].items():
        ps = by_id(s, bid).text_frame.paragraphs
        set_runs(ps[0], head)
        set_runs(ps[1], body)
    if "footnote" in c:
        set_runs(by_id(s, c["footnote"][0]).text_frame.paragraphs[0], c["footnote"][1])
    s.notes_slide.notes_text_frame.text = c["notes"]

p.save(DST)
print("ok")
