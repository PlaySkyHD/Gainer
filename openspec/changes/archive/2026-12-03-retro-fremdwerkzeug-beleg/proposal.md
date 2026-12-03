## Why

Im Readiness-Preflight zu #598 war ein Retro-Vorschlag nicht umsetzbar, weil er das Verhalten von `actions/upload-artifact`, `gh run download` und `flutter test --update-goldens` nur annahm. `retro/SKILL.md` Schritt 4 prüft Zahlen, Pfade, Befehle und API-Namen gegen den Code, verlangt aber keinen Beleg für Fremdwerkzeug-Verhalten; diese Regel gilt bisher nur im Refinement (`refinement-readiness.md`, #535, #591). Issue: #605.

## What Changes

- `.agents/skills/retro/SKILL.md`, Schritt 4: neuer Punkt direkt nach „Check every number, threshold, path, command and API name …“. Hängt der Vorschlag vom Verhalten eines Fremdwerkzeugs oder einer Action ab, belegt die Retro es wie in `refinement-readiness.md` (kurzer Lauf mit Befehl, Version und Ausgabe oder Doku-Stelle mit Version), sonst markiert sie diesen Teil des Issues als Hypothese.
- Der Verweis ist ein Dokumentverweis, keine neue Skill-Kante; `layers.json` und `docs/skill-graph.html` bleiben unverändert.

Non-Goals: keine Änderung an `refinement-readiness.md`, an der Refinement-Regel oder am Delivery-Preflight. Keine Breaking Changes, keine Security-Auswirkung, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Umgebung, keine Phase der Produkt-Kernjourney.

## Capabilities

### New Capabilities

_Keine._

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Retro belegt Fremdwerkzeug-Verhalten im Vorschlag“.

## Impact

- Datei: `.agents/skills/retro/SKILL.md` (Schritt 4).
- Spec: `openspec/specs/agent-workflows/spec.md`.
