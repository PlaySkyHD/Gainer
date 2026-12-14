# Design

## Context

Siehe proposal.md. `.gitattributes` enthält bisher nur `* text=auto eol=lf`. Das Ruleset von `main` verlangt keinen aktuellen Branch. `scripts/pr_wait.py` blockiert nur bei `dirty` und `behind`. `merge-gate.md` gilt in jeder Delivery vor dem Merge, `batch-delivery.md` nur im Batch.

## Goals / Non-Goals

**Goals:**
- Gleichzeitiges Anhängen am Ende einer Hauptspec löst ein lokaler Merge ohne Handarbeit.
- Ein PR mit `clean` und grünen Belegen braucht keine neue Runde, nur weil main weitergelaufen ist.

**Non-Goals:**
- GitHubs Mergeability ändern: GitHub wertet `merge=union` nicht aus (community#9288).
- Merge-Treiber für `openspec/changes/**`, andere Einfügeposition in `openspec archive`.

## Decisions

- **`merge=union` statt eigenem Merge-Treiber:** eingebaut in Git, keine Installation pro Checkout. Ein eigener Treiber bräuchte `git config` je Klon und wäre bei Reviewern und in CI nicht aktiv.
- **Nur `openspec/specs/**/spec.md`:** Change-Deltas sind pro PR neu, Union dort würde echte Konflikte verdecken.
- **Regel in merge-gate.md statt nur in batch-delivery.md:** merge-gate gilt vor jedem Merge. batch-delivery verweist darauf und ergänzt die Pflichten nach einem lokalen Main-Merge.
- **Baum-Prüfung mit `git merge-tree --write-tree` und `git archive`:** prüft genau den Baum, den GitHub mergen würde, ohne Checkout oder neuen Commit. Die Validierung läuft im Temp-Verzeichnis mit der gepinnten CLI.
- **Test nutzt die `.gitattributes` des Repos:** Der Test kopiert die Datei in ein Temp-Repo, statt die Zeile zu wiederholen, damit er das echte Attribut belegt (Vorbild `tests/skills/test_githooks.py`).

## Risks / Trade-offs

- [Union behält bei zwei Änderungen derselben Anforderung beide Fassungen, ohne Konflikt] → Pflicht zur strikten Validierung und zur Diff-Prüfung gegen main nach jedem lokalen Main-Merge; `review_brief.py --merge-of` markiert die Spec zusätzlich.
- [Zwischen zwei angehängten Blöcken fehlt eine Leerzeile] → für die Validierung ohne Belang.
- [GitHub meldet weiter Konflikte am Spec-Ende] → lokaler Main-Merge löst sie ohne Handarbeit; neuer Head mit Belegen bleibt nötig.
