## Context

`merge_section`, `fix_section` und `taken_coverage` übernehmen die Abdeckung des Vor-Heads und verweisen für die ID auf die Prior-Datei. `check_options` prüft nur, ob `--prior` angegeben ist.

## Decisions

- **Abschnitt auch für Runde 1:** Sonst wäre die erste Fix-Nachprüfung nie zuordenbar.
- **SHA in der Überschrift:** volle SHA oder mindestens ihre ersten 7 Zeichen, Backticks erlaubt. Das Skript löst den Vor-Head zur vollen SHA auf und vergleicht den Anfang. Verworfen: die SHA irgendwo im Text suchen, denn „behoben mit Commit“ nennt ebenfalls SHAs.
- **Reviewer-Zeile wird geprüft:** Eine Prüfung nur des Abschnitts hätte den beobachteten Fall (Abschnitt vorhanden, ID fehlt) nicht gemeldet.
- **Mehrere Runden:** Der Abschnitt darf an beliebiger Stelle stehen, alle Abschnitte gehen in den Brief. Tragen mehrere dieselbe SHA, genügt einer mit Reviewer-Zeile.
- **Zeitpunkt:** bei jedem `--fix-of` und `--merge-of`, auch vor einem Rückfall auf die volle Runde. Ohne diese Optionen bleibt `--prior` ungeprüft.
- **Fehler:** `BriefError`, also Exit 1, Meldung auf stderr und kein Brief auf stdout.

## Risks

- Das Skript erkennt nur, dass eine Reviewer-Zeile da ist, nicht ob ID und Abdeckung stimmen. Das bleibt Aufgabe des Aufrufers.
