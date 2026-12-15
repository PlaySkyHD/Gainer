# Design

## Context

Nachstellung im Wegwerf-Repo (Issue #1099): Ein Revert direkt nach dem Archiv-Commit ist trivial und entfernt die Anforderung korrekt. Liegt zwischen Archiv und Revert ein Main-Merge, der ebenfalls am Ende derselben Hauptspec anhängt, löst `git revert` einen echten Dreiwege-Merge aus; der union-Treiber behält dann beide Seiten, also auch die eigene Anforderung. `review_brief.py` erzeugt die Merge-Nachprüfung nur, wenn der Head ein Merge-Commit mit zwei Eltern ist (`merge_precondition`); ein Fix-Commit danach führt zur vollen Runde, derselbe Fix per Amend im Merge-Commit erscheint im Delta-Scope mit Vermerk `(a)`.

## Goals / Non-Goals

**Goals:**
- Nach einem Archiv-Revert enthält der Branch keine eigenen Hauptspec-Änderungen mehr.
- Bereinigungen nach einem Main-Merge erhalten die Merge-Nachprüfung.

**Non-Goals:**
- Merge-Strategie ändern, Skripte ändern.

## Decisions

- **Drei-Punkt-Diff mit `--exit-code`**: `origin/main...HEAD` vergleicht mit der Merge-Base; ein Zwei-Punkt-Diff zeigte seit dem letzten Merge neue main-Anforderungen als Fehlalarm. Der Exit-Code entscheidet statt leerer Ausgabe: 0 leer, 1 Reste, sonst unbekannt.
- **Wiederherstellung aus der Merge-Base** statt Handentfernung: Nach dem Revert ändert der Branch die Hauptspecs nicht (einziger Schreiber ist der Archiv-Commit), die main-Fassung ist also exakt das Soll; das erfasst auch union-Leerzeilenreste.
- **Nur bei sauberem `openspec/specs`**: `git revert` läuft auch bei uncommitteten Änderungen an anderen Hauptspecs durch, und die Wiederherstellung würde sie überschreiben (Codex-Befund Runde 1, nachgestellt). Ist `git status --porcelain -- openspec/specs` nicht leer, hält der Agent an, statt Änderungen zu verwerfen.
- **Amend nur vor dem Push** von Revert- bzw. Merge-Commit. Ist er schon gepusht, kein Force-Push (pr-delivery Schritt 6): eigener Commit, für die Merge-Bereinigung gilt dann die volle Runde.
- Die vollständige Revert-Bedingung steht nur in `implement-issue/SKILL.md`, die Merge-Commit-Bedingung nur in `batch-delivery.md`; `merge-gate.md` verweist bereits auf `batch-delivery.md`.

## Risks / Trade-offs

- Nimmt ein künftiger Workflow weitere Hauptspec-Änderungen außerhalb des Archiv-Commits vor, verwürfe die Wiederherstellung sie; derzeit gibt es keinen solchen Schreiber.
