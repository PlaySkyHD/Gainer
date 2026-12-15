# Design

## Context

Siehe proposal.md. `review_brief.py --merge-of` prüft mechanisch, ob ein Head nur main in einen vollständig geprüften Vor-Head merged, und nennt dann einen Delta-Scope. Für Fix-Commits ohne Merge fehlt ein solcher Weg.

## Goals / Non-Goals

- Ziel: Folgerunde nach einem Fix prüft nur `git diff <vor-head> <head>` und übernimmt die Abdeckung des Vor-Heads; Claude und Codex laufen weiter am aktuellen Head mit demselben Brief.
- Kein Ziel: Regeln, wann eine Folgerunde nötig ist, und Rundengrenze (#950). Merge-Kriterien bleiben: Review am aktuellen Head.

## Decisions

- **Vorbedingungen**, in dieser Reihenfolge, jede mit eigenem Grund im Abschnitt „Fix-Nachprüfung nicht möglich: <Grund>“: Vor-Head gleich Head; Vor-Head kein Vorfahr (`git rev-list --count <head>..<vor-head>` ungleich 0); Merge-Commit dazwischen (`git rev-list --merges <vor-head>..<head>`); Merge-Basis weicht ab (`git merge-base <basis> <vor-head>` ungleich der Merge-Basis von Basis und Head). Die Basis ist im Skript schon die Merge-Basis von `--base` und Head; bei fehlenden Merges ist der Vergleich gleichwertig zu `merge-base(base, V) == merge-base(base, H)` aus dem Issue. Ein Main-Merge zwischen Vor-Head und Head ist damit immer ein Rückfall; dafür gibt es `--merge-of` am Merge-Commit und danach `--fix-of` ab diesem.
- **Delta-Scope:** genau die Dateien aus `git diff --no-renames <vor-head> <head>`; Umfangsvermerke (`read_extent`) aus Löschungen und Zeilenzahlen dieses Deltas, damit eine im Fix gelöschte Datei „am Head gelöscht“ erhält, auch wenn sie an der Basis fehlte.
- **Pflichtpfade:** weiterhin aus allen geänderten Dateien des PRs, damit die Delta-Prüfung dieselben Regeln anwendet wie die volle Runde.
- **Wiederverwendung:** `changed_files`, `read_extent`, `head_line_counts`, `entry`, `delta_count`; `fallback_section` und die Delta-Zeile im Berichtsformat sind für Merge- und Fix-Nachprüfung gemeinsam. `--fix-of` und `--merge-of` schließen sich aus, weil ein Head nicht zugleich Merge- und Fix-Nachprüfung ist.
- **Spec „Review-Brief per Skript“:** nimmt bisher nur die Merge-Nachprüfung von der Pflicht aus, jede geänderte Datei am Head zu lesen. Sie wird gleichlautend um die Fix-Nachprüfung ergänzt (497 Zeichen, Szenarien unverändert); das Refinement nannte sie nicht, sie folgt aber direkt aus dem Delta-Scope.
- **Kette:** Der Text der Merge- und der Fix-Nachprüfung nennt einen per Merge- oder Fix-Nachprüfung belegten Vor-Head als vollständig geprüft. Das Skript kann das nicht prüfen; die Prior-Datei hält die Task-IDs der Kette.

## Risks / Trade-offs

- Ein Fix kann Verhalten außerhalb des Deltas ändern (Aufrufer eines geänderten Symbols). Der Auftrag verlangt deshalb Befunde auch an Stellen, deren Verhalten das Delta ändert, mit `graphify query` oder `git grep`.
- Leeres Delta (etwa ein leerer Commit) ergibt Delta-Scope „leer“; die Runde prüft dann nur die als behoben gemeldeten Befunde.
