# Design

## Kontext

`cd` sucht ein Ziel, dessen erste Komponente nicht `/`, `.` oder `..` ist, zuerst in `CDPATH`; findet es dort ein Verzeichnis, gibt es den Pfad auf stdout aus. `dirname` liefert bei relativem Aufruf solche Ziele (`scripts`, `tool`), ebenso `--out shots` in `screenshots.sh`.

## Entscheidungen

- **`CDPATH='' cd -- …` je Aufruf.** Die Zuweisung gilt nur für diesen Befehl, weil `cd` kein Special Builtin ist; `--` schützt vor Zielen mit führendem `-`. Verworfen: `unset CDPATH` am Skriptanfang, weil es leicht vergessen wird und sich nicht per Grep prüfen lässt.
- **Lint-Check `cd-cdpath` in `scripts/lint.sh`** über dieselbe Dateiliste wie shellcheck. Ein `awk`-Programm meldet jede Befehlsersetzung, die direkt mit `cd` beginnt: `$(cd `, `` `cd `` und `cd` am Anfang der nächsten Codezeile nach einem `$(` am Zeilenende. Kommentar- und Leerzeilen überspringt es, ohne diesen Zustand zurückzusetzen. Die korrekte Form beginnt mit `CDPATH=''` und trifft nicht. awk-Exit 0 (Treffer) und 2 (Fehler) sind Befunde, nur Exit 1 besteht. Ein zeilenweises `grep` reichte nicht, weil es Kommentare meldete und die mehrzeilige Form übersah (Codex-Review Runde 1). Bare `cd` prüft der Check nicht, weil absolute Ziele wie `"$(git rev-parse --show-toplevel)"` Fehlalarme wären; diese Fälle regelt die Instruction.
- **Vorbild in der Instruction ist `scripts/check_tla.sh`**, das bereits für andere Shell-Regeln Vorbild ist und auf `main` liegt.

## Risiken

- Der Check ist eine zeilenbasierte Heuristik ohne Shell-Parser. Ihm entgehen `cd` nach anderen Befehlen oder in einer Subshell (`$(foo; cd x)`, `$( (cd x) )`), `builtin cd` und `command cd`. Fehlalarme lösen `$(cd ` in Strings, Heredoc-Text und Kommentaren hinter Code aus; dort hilft die Form mit `CDPATH=''`. Im Repository gibt es keinen dieser Fälle; die Instruction gilt trotzdem.
