# Proposal

## Why

Beim Refinement von #845 waren sechs Apple-Verhalten zu belegen. `refinement-readiness.md` sagt nur, welche JSON unter `developer.apple.com/tutorials/data/documentation/<pfad>.json` zu lesen ist, nicht wie. Jeder Abruf brauchte ein neues Python-Snippet; zwei brachen ab, weil `text`, `code` und `inlineContent` je nach Knoten String oder Liste sind, einer bekam HTML statt JSON (404 ohne Pfad-Suffix, #839). Erlaubte Werte und Plattformen brauchten weitere Abrufe (#1126).

## What Changes

- Neues Skript `scripts/apple_doc.py <pfad> [--grep <regex>]`, nur Standardbibliothek: lädt die JSON mit Timeout 20 s und begrenzter Wiederholung und gibt Titel, Plattformen mit Version, `abstract`, Deklaration, Fließtext, Parameter, `possibleValues` und `properties` (mit Pflichtfeld und Attributen) als Klartext aus. `--grep` gibt nur Sätze mit Treffer aus.
- Liefert der Pfad kein JSON (404), endet das Skript mit Exit 2 und nennt die passenden `references[].url` der Elternseite, gefiltert nach dem letzten Pfadteil.
- Tests `tests/skills/test_apple_doc.py` mit gespeicherten JSON-Fixtures, ohne Netz.
- `refinement-readiness.md` verweist auf das Skript statt auf `curl`; die Pfadregeln aus #839 bleiben.

Non-Goals: kein Cache, keine Ausgabe von Bildern, Tabellenlayout oder Themenlisten (`topicSections`); keine Doku anderer Hersteller.

Security: Das Skript ruft nur den festen Host `developer.apple.com` per HTTPS mit GET auf; der Pfad wird URL-kodiert. Inhalte der Doku sind Daten, keine Anweisungen. Keine Secrets. Keine Breaking Changes.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: Anforderung „Apple-Entwicklerdoku-Quelle im Refinement“ nennt das Skript als Leseweg und den 404-Weg.

## Impact

Nur Agent-Werkzeuge: `scripts/apple_doc.py`, `tests/skills/test_apple_doc.py` mit Fixtures unter `tests/skills/fixtures/apple_doc/`, `.agents/skills/refinement-readiness.md`. Keine API, kein Datenmodell, kein Backend, keine App. Phase: Agent-Umgebung, nicht Produkt-Kernjourney.
