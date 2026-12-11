# Design

## Context

Siehe proposal.md und das Refinement in #921. Messungen (2026-12-10): Kopie des Caches (302 MB) 50 s, Extract danach 75 s; warmer Extract ohne Änderung 42 s; Lesen der Worktree-Liste über `<git-common-dir>/worktrees/*/gitdir` unter 2 s. Graphify schreibt Cache-Einträge per temporärer Datei und `os.replace` und löscht per `unlink`; geteilte Inodes werden nie verändert.

## Goals / Non-Goals

**Goals:** Der Sessionstart kehrt spätestens nach etwa 45 s zurück; der Graph wird trotzdem vollständig gebaut, und Agents können verlässlich auf ihn warten.

**Non-Goals:** siehe proposal.md.

## Decisions

- **Worker-Prozess:** `graphify_session_start.py --worker <run-id>` übernimmt die bisherige Arbeit unter dem Lock. Der Hook startet ihn mit `sys.executable` abgekoppelt: POSIX `start_new_session=True`, Windows `DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP`, stdin/stdout/stderr auf `DEVNULL`. Die `run-id` ist eine UUID (hex) und wird geprüft.
- **Status:** Der Worker schreibt am Ende `session-start.status` als JSON (`run_id`, `state` `done`/`failed`, `nodes`, `edges`, `seeded` bzw. `error`) atomar per temporärer Datei und `os.replace`. `BUILD_TIMEOUT` und `LOCK_TIMEOUT` (je 180 s) gelten im Worker.
- **Laufkennung:** `session-start.run` nennt den zuletzt gestarteten Lauf; nur der Hook schreibt ihn, vor dem Start des Workers. Der Worker schreibt den Status noch unter dem Lock, damit ein älterer Worker das Ergebnis eines neueren nicht nachträglich überschreibt. Hat beim Erhalt des Locks ein später gestarteter Lauf den Graphen schon erfolgreich gebaut, überspringt ein älterer Worker den Extract, denn sein Ergebnis wäre nicht aktueller; nach einem Fehlschlag des neueren Laufs baut er trotzdem. Scheitert der Hook vor dem Worker-Start (fehlende CLI, Startfehler), schreibt er einen Fehlerstatus für seinen Lauf, damit `--wait` kein älteres Ergebnis bestätigt.
- **Budget:** `SYNC_BUDGET = 45` als Konstante, Tests patchen sie. Der Hook wartet auf den Status seiner eigenen `run-id` oder den Erfolg eines später gestarteten Laufs; danach Hintergrundhinweis mit Exit 0.
- **Windows:** `os.replace` scheitert dort, solange ein Leser die Statusdatei offen hält; das Schreiben wiederholt es kurz.
- **`--wait`:** wartet höchstens `BUILD_TIMEOUT + LOCK_TIMEOUT` auf einen Status zum Lauf aus `session-start.run`. Ist der Lock frei und passt der Status trotzdem mehrere Sekunden lang nicht, ist der Worker ohne Ergebnis beendet worden; `--wait` meldet das als Fehler statt bis zum Timeout zu warten. Läuft kein Worker und passt der Status, kehrt es sofort zurück.
- **Cache-Quelle:** Kandidaten sind der Hauptcheckout (Elternordner von `--git-common-dir`) und die Pfade aus `<git-common-dir>/worktrees/*/gitdir`, ohne `git`-Aufruf je Worktree. Der aktuelle Worktree und unerreichbare Pfade fallen weg. Gewählt wird der Kandidat mit `graphify-out/cache/ast` und dem jüngsten `graphify-out/graph.json` (mtime).
- **Hardlink:** Verzeichnisse in `cache/ast.seeding` anlegen, jede Datei per `os.link`, `*.tmp` überspringen; scheitert ein Link mit `OSError`, Datei kopieren; inzwischen verschwundene Dateien überspringen. Erst danach in `cache/ast` umbenennen. Sonstiger Fehler: Staging verwerfen, Logzeile, kalter Aufbau. Der Graph wird nie übernommen. Hardlinks sind sicher, weil graphify Einträge nur ersetzt oder löscht.

Verworfen: nur die Cache-Quelle verbessern (Messung zeigt, dass das unter Last nicht reicht); Startfenster des Hosts oder Hardware ändern (host-spezifisch).

## Risks / Trade-offs

- [Agent nutzt den Graphen vor Abschluss] → Kontext und `systemMessage` verlangen `--wait`; `CLAUDE.md` wiederholt das für Unteragenten.
- [Worker wird beendet, ohne Status zu schreiben] → `--wait` erkennt den freien Lock und meldet einen Fehler; ein erneuter Hook-Aufruf baut neu.
- [Ein älterer Worker überschreibt den Fehlerstatus, den ein neuerer Hook vor dem Worker-Start ohne Lock geschrieben hat] → `--wait` meldet dann „ohne Ergebnis“ mit Exit 1 statt der konkreten Ursache; ein falscher Erfolg entsteht nicht.
- [Parallele Starts überschreiben die Statusdatei] → Jeder Hook wartet auf seine eigene `run-id`; im ungünstigen Fall meldet er den Hintergrundhinweis, `--wait` liefert danach das Ergebnis.
