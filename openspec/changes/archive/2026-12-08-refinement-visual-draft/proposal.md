# Proposal

## Why

Im Refinement von #751 stellte der Agent im hybrid-Modus neue Kacheln und einen Tagesstreifen nur als Text mit ASCII-Vorschau vor und veröffentlichte das Design als `ready`. Erst ein danach erbetener HTML-Entwurf brachte die Bestätigung und die Teilung des Issues, sodass #751 ein zweites Mal veröffentlicht und geprüft werden musste. Die Designphase in `.agents/skills/refinement-readiness.md` verlangt nur, eine Skizze zu „ergänzen“, und sagt nicht, wann und in welcher Form der Nutzer sie sieht.

## What Changes

- `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“: Der Satz zur Skizze wird ergänzt. Führt ein Issue neue sichtbare Elemente ein (Kacheln, Diagramme, neue Layouts), zeigt hybrid vor der Veröffentlichung einen visuellen Entwurf (eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau) und hält die Bestätigung des Nutzers mit Datum unter den Entscheidungen fest. Agentic erzeugt keinen Entwurf als Ersatz für eine fehlende Nutzerentscheidung; es gilt Schritt 6 von refinement (Entscheidungsabgleich, dort einzige Fassung; der Verweis vermeidet das Stichwort, das `test_decision_check_is_not_duplicated_in_readiness_contract` außerhalb von refinement ausschließt).

Non-Goals: keine Änderung an `refinement/SKILL.md`, `refine-issue/SKILL.md` oder apple-design; keine Ablage oder kein Upload des Entwurfs im Issue (festgehalten werden Bestätigung und Datum); keine neue Pflicht für agentic; kein Werkzeug eines bestimmten Clients.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Visueller Entwurf im hybrid-Refinement“.

## Impact

Betroffen sind `.agents/skills/refinement-readiness.md` und der Dokumenttest `tests/skills/test_refinement_readiness.py`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
