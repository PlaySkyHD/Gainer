# Proposal

## Why

Review-Befunde wurden nur an der gemeldeten Stelle behoben; Folgerunden fanden dieselbe Ursache an weiteren Stellen (#868: PR #858, #875, #892, #895, #896, #912, #920, #951). Jede Runde liest den ganzen Diff neu und erzeugt einen neuen Head mit CI und Sonar. Weder Reviewer noch Fix-Schritt müssen bisher andere Stellen derselben Ursache suchen.

## What Changes

- `code-review/SKILL.md`: Der aufrufende Workflow sucht vor jedem Fix dieselbe Ursache an allen Stellen des Diffs (Aufrufer, Wege in denselben Zustand, Schreiber derselben Daten, beide Grenzen eines Wertebereichs), prüft eine vom Reviewer genannte gemeinsame Wurzel zuerst, durchsucht bei Verhaltens- oder Spec-Delta-Änderung alle Change-Artefakte und bei Spec-Mustern alle Szenarien desselben Requirements, behebt gemeinsam und nennt die geprüften Stellen für `--prior`.
- Reviewer: `code-review.instructions.md` („Ausgabe“), das Berichtsformat von `review_brief.py` und der Absatz „Liefere …“ in `code-review/SKILL.md` verlangen je Befund die übrigen Stellen derselben Ursache; sie zählen als ein Befund. Die Befundgrenzen bleiben unverändert.
- Test in `tests/skills/test_review_brief.py`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Fix aller Stellen derselben Ursache“.

## Impact

- Betroffen: `.agents/skills/code-review/SKILL.md`, `.agents/instructions/code-review.instructions.md`, `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`. Das Codex-Review nutzt denselben Brief und erbt das Berichtsformat. Keine Produktfunktion, keine APIs, keine Daten.
- Non-Goals: Rundenzahl und Rundenauslöser (#950, #877), Sichern der `--prior`-Datei (#914), fachliche Sync-Regel (#861), Kopien der Regel in `implement-issue` und `pr-delivery` (beide triagieren über code-review).
