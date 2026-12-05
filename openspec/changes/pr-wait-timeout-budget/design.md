# Design

## Context

`watch()` bildet die Deadline einmal aus `time.monotonic() + timeout * 60`. Der pending-Pfad und der Lesefehlerpfad schlafen danach je `args.interval`; nur der erfolgreiche Lesepfad vergleicht mit der Deadline. Nachstellung mit Fake-Uhr (`--timeout 1 --interval 50`): pending startet Snapshots bei 0/50/100, Lesefehler bei 0/50/100/150/200. Siehe proposal.md.

## Goals / Non-Goals

**Goals:**
- Pausen enden spätestens an der Deadline; danach höchstens ein abschließender Snapshotversuch.
- Ein Lesefehler an oder nach der Deadline endet mit Exit 2 ohne weiteren Retry.

**Non-Goals:**
- Abbruch laufender Netzwerkaufrufe oder ein Gesamtlimit pro Snapshot.
- Threads, Parallelprozesse, Prozess-Suche oder eine äußere Poll-Schleife.

## Decisions

- **Gekappte Pause als kleiner Helfer.** `pause(deadline, interval)` schläft `min(interval, max(0, deadline - monotonic()))` und überspringt `sleep` bei 0. Beide Schlafstellen nutzen ihn; die Restzeit wird unmittelbar vor dem Schlaf frisch gelesen. Alternative: Restzeit einmal pro Iteration berechnen – verworfen, weil Logging/Auswertung dazwischen Zeit kosten.
- **Abschluss über die Deadline nach dem Versuch.** Nach jedem Snapshotversuch (erfolgreich oder Lesefehler) wird `monotonic() >= deadline` geprüft. Erfolgreich: Bericht ausgeben, Exit nach Verdict (pending → 3). Fehler: „not readable“, Exit 2. Damit ist sowohl der Snapshot nach der gekappten Pause als auch ein über die Deadline laufender Snapshot der Abschluss. Ein frisches ready/merged/action wird unabhängig von der Deadline gemeldet.
- **Kein alter Snapshot als Antwort.** Der Fehlerpfad gibt nur die Diagnose aus; der zuletzt gelesene Snapshot wird nicht gerendert.
- **Fehlerzähler unverändert.** `MAX_FAILED_POLLS` aufeinanderfolgender Fehler bleibt; erfolgreiches Lesen setzt ihn zurück.
- **Cursor.** `since` wird einmal vor der Schleife bestimmt und für alle Versuche verwendet (unverändert).
- **Sonar.** Der Loop bleibt eine `while True`-Schleife mit `return`; die Verzweigungen bleiben flach, damit S3776 nicht steigt. Keine neuen Regeln aus S2190/S3516 betroffen: Der Helfer ist nicht rekursiv und gibt keinen Konstantwert zurück.

## Risks / Trade-offs

- [Ein Snapshot kann wegen mehrerer API-Aufrufe deutlich länger als eine Sekunde dauern] → Der Vertrag verspricht kein wall-clock-genaues Ende; Skilltexte verlangen, die Netzwerkdauer eines Abschlussversuchs ins Werkzeugbudget einzurechnen.
- [Tests mit fester Liste von `monotonic()`-Werten brechen bei zusätzlichen Uhrabfragen] → Tests nutzen eine Fake-Uhr, die nur durch `sleep` und simulierte Lesedauer fortschreitet.
