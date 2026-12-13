# Design

## Context

Siehe proposal.md – Why. `main` löst `--base` und `--head` über `resolve_commit` (stdin, Sonar S8705) zu SHAs auf und reicht die Basis unverändert an `changed_files` (`git diff <base> <head>`), `goal_section` und `scope_section`.

## Goals / Non-Goals

- Ziel: Eine einzige Stelle in `main` legt die effektive Basis fest; alle Abschnitte des Briefs nutzen sie.
- Kein Ziel: Änderungen an Abschnitten, Leseumfang oder Merge-Nachprüfung (#873, #877).

## Decisions

- **Merge-Base in `main` nach `resolve_commit`**: `git merge-base <base-sha> <head-sha>` mit nur geprüften SHAs als Argument. Damit stimmen Dateiliste, „Basis“ und Diff-Befehl überein.
  - Verworfen: `git diff base...head` (drei Punkte) nur in `changed_files` – „Basis“ und der Diff-Befehl im Brief blieben falsch.
  - Verworfen: nur Prosa in code-review Schritt 4 – genau dieser Fehler passierte trotz der Regel in pr-delivery.
- **Kein gemeinsamer Vorfahr**: `git merge-base` endet mit Exit 1; der vorhandene `git`-Helfer meldet das als `BriefError`, das Skript endet mit Exit 1 ohne Brief.

## Risks / Trade-offs

- [Ein Aufrufer will bewusst gegen die Spitze eines abgezweigten Basis-Branches vergleichen] → Kein bekannter Anwendungsfall; Review-Scope ist laut pr-delivery und Hauptspec immer die Merge-Base.
