# Design

## Kontext

`merge=union` löst gleichzeitiges Anhängen am Ende einer Hauptspec ohne Konflikt, verbindet die beiden angehängten Blöcke aber ohne Trennzeile. `openspec validate` prüft keine Leerzeilen; `openspec archive` schreibt die Hauptspec neu und setzt die Leerzeile nur nebenbei. Ein Merge ohne Konflikt löst keinen pre-commit-Hook aus.

## Entscheidungen

- **Prüfung in `scripts/lint.sh`**, weil der CI-Job `lint` sie an jedem PR-Head ausführt, auch nach einem Main-Merge. Verworfen: `.githooks/check-openspec.sh` (kein Hook beim Merge ohne Konflikt), eigener Merge-Treiber (größerer Eingriff, #969 hat `union` bewusst gewählt).
- **awk-Funktion `spec_blank_lines` nach dem Vorbild `cd_cdpath`.** Eigene Dateiliste über `existing ':(glob)openspec/specs/*/spec.md'`, also dieselbe Auswahl getrackter und neuer, nicht ignorierter Dateien wie die übrigen Prüfungen. Die Magic `:(glob)` ist nötig, weil `*` in einem gewöhnlichen Git-Pathspec auch `/` trifft und sonst verschachtelte Dateien wie `openspec/specs/<capability>/examples/spec.md` mitprüfte (Codex-Review Runde 1). Treffer: `FNR > 1`, außerhalb eines Codeblocks, Zeile passt auf `^###?#? `, Vorzeile nicht leer oder nur Leerraum. Ausgabe `Datei:Zeile: Überschrift`. awk-Exit 0 (Treffer) und 2 (Fehler) sind Befunde, nur Exit 1 besteht.
- **Codeblöcke**: Eine Zeile, die mit drei Backticks beginnt, schaltet den Zustand um; `FNR == 1` setzt ihn je Datei zurück. Heute hat keine Hauptspec einen Codeblock, die Ausnahme verhindert Fehlalarme bei künftigen Beispielen.
- **Kein Intervall-Ausdruck `{2,4}`**, damit auch ältere mawk-Versionen das Muster verstehen.

## Heuristik-Grenzen

- Codeblöcke mit `~~~` oder eingerückte Codeblöcke erkennt die Prüfung nicht; eine Überschriftzeile darin würde gemeldet. Hauptspecs nutzen beides heute nicht.
- Eine Fence-Zeile mit vier oder mehr Backticks oder eine nicht geschlossene Fence wird nur per Umschalten behandelt, nicht nach CommonMark-Regeln.
- Überschriften ab `#####` und `#` prüft sie nicht; OpenSpec nutzt `##` bis `####`.
- Leerzeilen nach Überschriften oder innerhalb von Anforderungen prüft sie nicht.

## Risiken

- Ein neuer Treffer auf main macht `lint` in jedem PR rot, bis die Zeile ergänzt ist. Das ist gewollt: Die Lücke fällt sofort auf statt zufällig.
