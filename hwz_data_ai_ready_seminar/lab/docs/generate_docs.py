"""Erzeugt die zwei ACME-Richtlinien (2026 gültig, 2023 veraltet) als PDF.

Aufbau: Seite 1 Geltungsbereich + Rabatte (Freigabeklausel 2.1 am Seitenende),
Seite 2 Retouren, Seite 3 bewusst leer (-> leerer Chunk beim naiven Chunking),
Seite 4 Kulanz + Zuständigkeiten. Text deutsch (Schweiz, «ss»).
Aufruf: python3 lab/docs/generate_docs.py   (benötigt reportlab)
"""
from pathlib import Path

from reportlab.lib.pagesizes import A4
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

OUT = Path(__file__).parent
FONT_DIR = Path('/System/Library/Fonts/Supplemental')
pdfmetrics.registerFont(TTFont('Arial', str(FONT_DIR / 'Arial.ttf')))
pdfmetrics.registerFont(TTFont('Arial-Bold', str(FONT_DIR / 'Arial Bold.ttf')))


def rules(year):
    if year == 2026:
        return dict(rabatt=10, retoure=30, gueltig='01.01.2026', freigabe='Leitung Verkauf',
                    hinweis='Diese Fassung ersetzt die Richtlinie vom 01.01.2023 vollständig.')
    return dict(rabatt=15, retoure=14, gueltig='01.01.2023', freigabe='Teamleitung Verkauf',
                hinweis='Erste Fassung der Richtlinie.')


def pages(year):
    r = rules(year)
    p1 = [
        ('h', 'ACME GmbH – Richtlinie Rabatte und Retouren'),
        ('p', f'Gültig ab {r["gueltig"]}. {r["hinweis"]} Eigentümerin: Leitung Verkauf.'),
        ('h', '1. Geltungsbereich'),
        ('p', 'Diese Richtlinie gilt für alle Mitarbeitenden im Verkauf, im Kundendienst und in der '
              'Auftragsabwicklung der ACME GmbH. Sie regelt, welche Preisnachlässe, Retouren und '
              'Kulanzleistungen gewährt werden dürfen und wer diese freigibt.'),
        ('p', 'Ziel ist, dass Kundinnen und Kunden in allen Verkaufsregionen (Nord, Süd, Ost, West) '
              'gleich behandelt werden. Jeder Preisnachlass wird im CRM mit Begründung, Betrag und '
              'freigebender Person erfasst. Nicht erfasste Rabatte gelten als nicht gewährt.'),
        ('p', 'Die Richtlinie gilt für Geschäftskunden (B2B) und Privatkundschaft (B2C) gleichermassen. '
              'Abweichende Vereinbarungen in Rahmenverträgen mit Geschäftskunden gehen dieser '
              'Richtlinie vor, sofern sie von der Leitung Verkauf unterzeichnet sind.'),
        ('p', 'Fragen zur Auslegung beantwortet die Leitung Verkauf. Die Richtlinie wird jährlich '
              'überprüft und bei Bedarf angepasst. Änderungen werden allen Mitarbeitenden per '
              'E-Mail und im Intranet mitgeteilt.'),
        ('h', '2. Rabatte'),
        ('p', 'Rabatte sind ein Instrument zur Kundenbindung, nicht zur Umsatzsteigerung um jeden Preis. '
              'Vor jedem Rabatt prüfen Mitarbeitende, ob ein Mengenrabatt, ein Aktionspreis oder '
              'eine Kulanzleistung besser passt. Kumulierte Rabatte werden addiert.'),
        ('p', 'Saisonale Aktionen (zum Beispiel im November und Dezember für die Privatkundschaft) '
              'werden zentral vom Marketing festgelegt und gelten nicht als individueller Rabatt. '
              'Sie zählen nicht an die Freigabegrenze nach Ziffer 2.1 an.'),
        ('p', 'Bei Geschäftskunden mit einem Jahresumsatz über CHF 100\'000 kann die Leitung Verkauf '
              'einen Rahmenrabatt vereinbaren. Dieser wird im Kundenstamm hinterlegt und automatisch '
              'auf jede Bestellung angewendet.'),
        ('p', f'2.1 Rabatte ohne Freigabe: Mitarbeitende im Verkauf dürfen einen Rabatt von höchstens '
              f'{r["rabatt"]} % auf den Listenpreis ohne weitere Freigabe gewähren. Höhere Rabatte '
              f'benötigen die schriftliche Freigabe der {r["freigabe"]}.'),
    ]
    p2 = [
        ('h', '3. Retouren'),
        ('p', f'3.1 Kundinnen und Kunden können Ware innerhalb von {r["retoure"]} Tagen nach Lieferung '
              'ohne Angabe von Gründen zurückgeben. Die Ware muss unbeschädigt und vollständig sein.'),
        ('p', '3.2 Defekte Ware wird während der Garantiezeit von 24 Monaten kostenlos ersetzt oder '
              'repariert. Der Kundendienst entscheidet, ob ersetzt oder repariert wird.'),
        ('p', '3.3 Die Rückerstattung erfolgt innert zehn Arbeitstagen auf das ursprüngliche '
              'Zahlungsmittel. Versandkosten für Retouren trägt die ACME GmbH nur bei defekter Ware.'),
        ('p', '3.4 Jede Retoure wird im CRM mit Grund (defekt, falsch geliefert, nicht gefallen) erfasst. '
              'Häufen sich Retouren eines Produkts, informiert der Kundendienst das Produktmanagement.'),
    ]
    p4 = [
        ('h', '4. Kulanz'),
        ('p', f'4.1 Kulanzgutschriften bis {r["rabatt"]} % des Auftragswerts darf der Kundendienst '
              f'selbst gewähren. Darüber hinaus ist die Freigabe der {r["freigabe"]} nötig, auch bei '
              'Grosskunden und langjährigen Geschäftskunden.'),
        ('p', '4.2 Bei wiederholten Qualitätsmängeln eines Produkts informiert der Kundendienst das '
              'Produktmanagement innert fünf Arbeitstagen und dokumentiert die betroffenen Bestellungen.'),
        ('h', '5. Zuständigkeiten'),
        ('p', 'Eigentümerin dieser Richtlinie ist die Leitung Verkauf. Der Kundendienst ist für die '
              'Erfassung von Retouren und Kulanzleistungen zuständig, die Finanzabteilung für die '
              'monatliche Kontrolle der gewährten Rabatte.'),
    ]
    return [p1, p2, [], p4]


def draw_block(c, kind, text, y, x, width):
    font, size = ('Arial-Bold', 12) if kind == 'h' else ('Arial', 10.5)
    c.setFont(font, size)
    if kind == 'h':
        y -= 6
    line = ''
    for word in text.split(' '):
        trial = (line + ' ' + word).strip()
        if pdfmetrics.stringWidth(trial, font, size) > width:
            c.drawString(x, y, line)
            y -= 14
            line = word
        else:
            line = trial
    c.drawString(x, y, line)
    return y - (16 if kind == 'h' else 20)


def build(year):
    r = rules(year)
    path = OUT / f'ACME_Richtlinie_Rabatte_Retouren_{year}.pdf'
    c = canvas.Canvas(str(path), pagesize=A4)
    c.setTitle(f'ACME GmbH Richtlinie Rabatte und Retouren {year}')
    c.setAuthor('ACME GmbH, Leitung Verkauf')
    c.setSubject(f'Gültig ab {r["gueltig"]}')
    w, h = A4
    for i, blocks in enumerate(pages(year), start=1):
        c.setFont('Arial-Bold', 9)
        c.drawString(2 * cm, h - 1.3 * cm, 'ACME GmbH · Industriestrasse 12 · 8005 Zürich')
        c.drawRightString(w - 2 * cm, h - 1.3 * cm, f'Seite {i} von 4')
        y = h - 2.6 * cm
        for kind, text in blocks:
            y = draw_block(c, kind, text, y, 2 * cm, w - 4 * cm)
            assert y > 2 * cm, f'Seite {i} läuft über'
        c.showPage()
    c.save()
    print('geschrieben:', path.name)


if __name__ == '__main__':
    build(2026)
    build(2023)
