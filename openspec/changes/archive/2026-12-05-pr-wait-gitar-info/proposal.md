# Proposal

## Why

`scripts/pr_wait.py` meldet jeden fertigen Kommentar von `gitar-bot[bot]` nach `--since` als Handlung (`comment_lines`). In #636 / PR #658, #638 / PR #673 und #668 / PR #678 waren das eine überholte „CI failed“-Analyse bei inzwischen grünem Check-Rerun oder ein `✅ Approved`-Review ohne offene Befunde. Jedes Mal endete der Helfer mit Exit 1 und kostete einen zusätzlichen manuellen Prüfdurchgang (Issue #659).

## What Changes

- `scripts/pr_wait.py`: eine isolierte, konservative Klassifizierung für genau `gitar-bot[bot]` und nur Top-Level-Kommentare (ohne `path`). Sie liest die äußeren `<details>`-/`<summary>`-Abschnitte strukturell mit `html.parser` aus der Standardbibliothek:
  - `CI failed` ist Info, wenn der neueste Lauf keines Checks am Head fehlgeschlagen ist; laufende oder fehlende Checks halten den PR weiter über `report.pending` offen.
  - `Code Review` ist Info nur mit `✅ Approved`, Risiko-Badge und entweder „No issues found“/„No open issues found“ ohne Unterabschnitte oder vollständig geschlossenem Zähler `n closed / n findings`, dessen Unterabschnitte alle mit ✅ beginnen.
  - `Verification` (nur Badges „No rules evaluated“/„Not enabled“), `Options`, TIP und Footer sind neutral und geben nichts frei.
  - Alles andere (unbekannter Abschnitt, Zusatztext, fehlerhafte Struktur, kein CI-/Review-Abschnitt, fremder Autor, Inline-Kommentar) bleibt Handlung. Spinner hat weiter Vorrang.
- Info-Kommentare stehen mit Autor, Grund und URL in `report.info` und bestimmen den `--since`-Hinweis nicht mehr; er folgt nur den Handlungs-Kommentaren.
- `tests/skills/test_pr_wait.py` mit den echten Kommentar-Bodys aus #658, #673 und #678 als Fixtures unter `tests/skills/fixtures/gitar/`.
- Modul-Docstring, `watch-pull-request/SKILL.md` und `babysit-pr/SKILL.md` knapp angleichen.
- Entscheidung: kein design.md; das Design steht im Issue. Verworfen: `gitar-bot` in `QUIET_BOTS` (blendet echte Befunde aus) und Textsuche nach `CI failed`/`Approved` im ganzen Body (zitierter Text würde freistellen).
- Non-Goals: Reviews mit `CHANGES_REQUESTED`, Inline-Kommentare, andere Autoren, Sonar-, Merge-, Head- und Check-Regeln bleiben unverändert. Keine GitHub-Writes, keine Netzabfrage in der Klassifizierung.
- Security: keine Auswirkungen; Kommentar-Bodys sind Daten. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: die Anforderung „PR-Watch wertet bearbeitete Kommentare“ nimmt die erkannten Gitar-Kommentare als Info aus.

## Impact

- Betroffen: `scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`, neue Fixtures, zwei Skill-Texte. Keine Produktkomponenten, APIs oder Datenmodelle.
