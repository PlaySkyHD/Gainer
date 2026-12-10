## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` b6e56251 am 2026-12-10:

- `refinement-readiness.md` Z. 24 verlangt für neue sichtbare Elemente im Klärungsmodus hybrid einen gezeigten Entwurf und die datierte Bestätigung des Nutzers. Wie der bestätigte Entwurf ins Issue kommt, steht dort nicht. Z. 15 verlangt allgemein, das Design „im Issue oder dauerhaft verlinkten, zugänglichen Artefakten“ festzuhalten, Z. 47 eine Übergabe, die „ohne Zugriff auf den vorherigen Chat verständlich“ ist.
- `git grep -n -i -E 'visuelle[nr]? Entwurf' origin/main -- .agents` trifft nur Z. 24. `refinement/SKILL.md` konsolidiert den Auftrag in Schritt 5 „gemäß Readiness-Vertrag“ und validiert ihn in Schritt 9 dagegen; Entwürfe regelt der Skill nicht eigens. Schritt 7 speichert den Auftrag nur.
- Die Hauptspec `agent-workflows` („Visueller Entwurf im hybrid-Refinement“, aus #756) regelt nur Zeigen und Bestätigen.
- Die heutigen Bodies von #804, #815 und #819 beschreiben den bestätigten Entwurf „hier vollständig“ je Ansicht; #789 hält „Visueller Entwurf bestätigt (2026-12-09)“ mit Beschreibung fest. Diese Form schreibt die Regel fest.
- #846 und #848 ändern Z. 24 an anderen Stellen (Beschriftungen bestehender Bildschirme, Vorlage für Apple-Watch-Entwürfe). #846 grenzt sich ausdrücklich von #840 ab.

## Goals / Non-Goals

Goals: Ein bestätigter Entwurf erreicht die Delivery vollständig über den Issue-Text, auch ohne den Rechner, auf dem er entstand.

Non-Goals: keine Prüfung per Skript, ob eine Beschreibung vollständig ist; das bleibt Urteil im Readiness-Preflight.

## Decisions

- **Ort: direkt nach „… die Bestätigung des Nutzers mit Datum unter den Entscheidungen festhalten.“** Der Satz gehört zum Ablauf mit bestätigtem Entwurf. Der folgende Satz zu agentic regelt, dass ohne Nutzerentscheidung kein Entwurf entsteht, und bleibt dahinter. Die Einfügungen aus #846 und #848 liegen weiter vorn im Punkt und kollidieren nicht.
- **Wortlaut aus dem Issue.** Er ist knapp; #846, #848, #826 und #839 ändern dieselbe Datei.
- **Text statt verlinktem Artefakt.** Z. 15 erlaubt allgemein dauerhaft verlinkte Artefakte. Für den bestätigten Entwurf verlangt die neue Regel Text, weil ein Bild VoiceOver-Texte nicht zeigt und weil die Entwurfsdateien bisher nur lokal lagen. Ein Bild im Issue bleibt als Ergänzung erlaubt. Die Regel verengt Z. 15 nur für diesen Fall und widerspricht ihr nicht.
- **Keine zweite Stelle in `refinement/SKILL.md`.** Die Schritte 5 und 9 verweisen auf den Readiness-Vertrag; eine Kopie müsste bei jeder Änderung mitgepflegt werden. Fehlt die Beschreibung, liefert der Delivery-Preflight nach Z. 51 schon `blocked-needs-refinement`.
- **ADDED statt MODIFIED.** Die Pflicht ist neu. Nach `implement-issue` Schritt 2 bekommt sie eine eigene Anforderung, statt „Visueller Entwurf im hybrid-Refinement“ zu verlängern.
- **Eigene Testdatei.** Folge-PRs ändern dieselbe Datei. Wie bei #838 und #849 hält ein eigener Test Konflikte mit `test_refinement_readiness.py` klein.

## Risks / Trade-offs

- [Textbeschreibung und bestätigter Entwurf weichen ab] → Der Agent schreibt die Beschreibung aus dem Entwurf, den der Nutzer bestätigt hat; ein beigefügtes Bild macht Abweichungen sichtbar.
- [Issues werden länger] → Die Regel gilt nur für Issues mit bestätigtem visuellem Entwurf, also mit neuen sichtbaren Elementen.
