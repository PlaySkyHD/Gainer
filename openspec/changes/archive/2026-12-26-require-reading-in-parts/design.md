# Design

## Context

Agent-Werkzeuge kürzen lange Ausgaben verschieden. `git diff fdfde354^1 fdfde354` (Merge von #1202) gibt 2.466.868 Bytes in 44.695 Zeilen aus; der Brief nennt genau diesen Befehl für den ganzen Diff.

## Decisions

- **Bytes statt Zeilen:** Die Grenze ist `READ_COMMAND_BYTES` (20.000), wie bei den Pflichtdateien. Von 4.835 Textdateien haben 192 einen Block von 400 Zeilen mit mehr als 20.000 Bytes, 7 sogar eine einzelne Zeile darüber.
- **Ungekürzt ist maßgeblich:** Die Grenze allein genügt nicht. Eine Datei gilt erst als gelesen, wenn jeder Teil ungekürzt vorlag.
- **Kein Werkzeugname:** Die Vorgabe nennt Ziel und Grenze. Fest ist nur der Befehl `git diff` oder `git show` mit eingesetzten SHAs; `<datei>` bleibt Platzhalter für den Reviewer.
- **Eine Funktion für alle drei Brief-Arten:** `read_in_parts(diff_command)` liefert den Text, auch ein Delta kann groß sein. `REREAD` hält den mit den Pflichtpfaden gemeinsamen Satz.
- **Keine Regel „gemeldete Lücke macht die Runde unvollständig“:** Der Brief geht auch an Codex, dessen Lücken nach `code-review/SKILL.md` nicht blockieren.

## Risks

- Ob Codex damit die volle Abdeckung erreicht, ist offen und kein Kriterium.
