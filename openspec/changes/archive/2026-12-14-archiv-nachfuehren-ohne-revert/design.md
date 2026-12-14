# Design

## Context

`openspec archive <change> -y` verschiebt den Change nach `openspec/changes/archive/<datum>-<name>/` und überträgt nur die Spec-Deltas in `openspec/specs/`. Kein CI-Schritt und kein Skript prüft Inhalte im Archivordner; die CI lehnt nur nicht archivierte Change-Ordner ab. `collect_release_changes.py` liest „Why“ und „What Changes“ aus archivierten Proposals, eine direkte Korrektur dort fließt also richtig in die Release-Notes ein.

## Goals / Non-Goals

**Goals:**
- Revert und Neuarchivierung nur noch dort, wo sie den Sync in die Hauptspecs betreffen: bei Änderungen an Spec-Deltas.
- Direkter, nachvollziehbarer Weg für Proposal, Design und Tasks mit fester Commit-Form.

**Non-Goals:**
- Archivierungszeitpunkt, Regeln für Review-Runden, Pre-commit-Validierung, `pr-delivery`, CI.

## Decisions

- **Unterscheidung nach Spec-Deltas (Vorschlag A aus dem Refinement).** Nur Spec-Deltas fließen in die Hauptspecs; nur dort braucht eine Änderung Revert und Neu-Sync.
- **Gemischte Nacharbeit nimmt den Revert-Weg für alles**, ohne zusätzlichen Nachführ-Commit, damit Planung und Spec in einem konsistenten Archiv landen.
- **Designänderung mit geänderter Anforderung zählt als Spec-Delta-Änderung**, damit die Hauptspec nicht hinter dem Design zurückbleibt.
- **Nachführ-Commits vor einem späteren Archiv-Revert zurücknehmen.** Ein Nachführ-Commit ändert Dateien, die der Archiv-Commit angelegt hat; ein direkter `git revert` des Archiv-Commits endet dann in einem modify/delete-Konflikt und verlöre die nachgeführten Inhalte. Deshalb zuerst die Nachführ-Commits rückwärts zurücknehmen, dann den Archiv-Commit, und ihre Änderungen im aktiven Change erneut anwenden (Befund Gitar in PR #1016).
- **Commit-Form `docs(openspec): <change> nachführen`** macht den Nachführ-Commit im PR-Verlauf erkennbar.
- **Kein neuer Prüfschritt:** Hauptspecs bleiben gleich, `openspec validate --specs --strict` ist nach einem Nachführ-Commit nicht neu nötig; die PR-CI validiert ohnehin jeden Head.
- **Verworfen: Archiv erst nach der letzten Review-Runde.** Das Review prüft dann den Sync nicht mehr, und der spätere Archiv-Commit erzeugt einen neuen Head, der ältere Review-Belege ungültig macht.

## Risks / Trade-offs

- [Agent hält eine Anforderungsänderung irrtümlich für reine Designänderung] → Die Regel nennt ausdrücklich, dass eine aus dem Design folgende Anforderungsänderung eine Spec-Delta-Änderung ist; der Revert-Weg bleibt immer erlaubt.
- [Neue Tasks im Archiv ohne Beleg] → Neue Tasks nur abgehakt nach belegtem Ergebnis.
