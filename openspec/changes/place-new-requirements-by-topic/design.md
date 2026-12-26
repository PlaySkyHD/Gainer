# Design

## Context

GitHub merged ohne `merge=union`. Nachgestellt an `cc2cc65d` mit `git merge-tree --write-tree`: Eigene und fremde neue Anforderung am Dateiende ergeben einen Konflikt; steht die eigene schon im Archiv-Commit weiter oben, entfällt er. Belege stehen in #1248.

## Decisions

- **Archiv-Commit ist führend:** Dort entfällt schon der erste Konflikt. Nur den Batch-Vertrag zu ändern, griffe erst nach dem ersten Konflikt.
- **Regel ohne Bedingung:** Sie gilt auch bei serieller Lieferung, weil der Lauf fremde PRs nicht kennt und die Reihenfolge der Anforderungen keine Bedeutung hat.
- **Batch-Vertrag als Rückfall:** Er regelt nur eigene Anforderungen, die nach einem Main-Merge am Dateiende oder direkt neben einer fremden neuen stehen.
- **Kein Skript:** Die Wahl der verwandten Anforderung braucht ein Urteil. `validate --specs --strict` und `spec-blank-lines` sichern den Textschritt ab.
- **Archiv-Revert unverändert:** Die bestehende Prüfung mit Wiederherstellung aus der Merge-Base fängt auch verschobene Anforderungen ab.

## Risks

- Wählen zwei parallele PRs dieselbe Stelle, bleibt ein Konflikt möglich. Dann greift die Regel im Batch-Vertrag.
