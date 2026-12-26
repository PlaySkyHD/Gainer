# Design

## Context

Trainingsscreen und kurzlebiges ViewModel eines Befehls speichern je das ganze Training. `ActiveWorkoutController` ordnet sie über `readyForCommand` und `editWithoutScreen`. Live Activity und Uhr folgen dem aktiven Training und dem Pausentimer. Server, Sync-Protokoll und lokales Schema ändern sich nicht.

## Decisions

1. **Erreichtes Ziel:** Der Coordinator vergleicht das Ziel in Millisekunden wie iOS und sendet ab dann „abgelaufen“ ohne Ziel. Scheitert ein Update, dessen Ziel inzwischen erreicht ist, sendet derselbe Durchlauf den aktuellen Stand neu. Andere Fehler behalten die Sperre von 30 Sekunden.
2. **Pause nach dem Speichern:** Das Future des Speicherns geht an die Pausenlogik. `lastRestUpdate` wird weiter synchron gesetzt und schließt das Speichern ein, weil die Karte vor der Bestätigung darauf wartet. Verworfen: Pause starten und bei Fehlern zurücknehmen, weil Benachrichtigung und Karte flackern. Haptik und Satzrückmeldung bleiben sofort.
3. **Erster Satz nach dem Start:** `TrainingPreferences.ensureLoaded()` liest einmal und gemeinsam über dieselbe Warteschlange wie Änderungen; bei einem Fehler gilt der aktuelle Wert, der nächste Satz versucht es erneut. Der Pausentimer meldet, wann sein laufendes Laden endet.
4. **Beenden:** `requestFinish` läuft als Änderung in `editWithoutScreen`. Befehle warten dadurch und finden danach kein aktives Training. Auch die Pausenbefehle der Uhr laufen dafür über `WorkoutSetCommands.run`.
5. **Zusammenführen:** Der Übungseditor liefert die ID der Zielübung (`ExerciseEditorResult.mergedInto`). Der Screen ordnet Training und Verlauf im Speicher sofort um, auch ungespeicherte und noch nie gespeicherte Blöcke; danach liest er beide in der Warteschlange der Speichervorgänge neu. Steht das gespeicherte Training noch bei der Quelle oder ist es nicht lesbar, speichert er seinen Stand erneut. Verworfen: das Ziel aus dem gespeicherten Training ableiten, weil ein ungespeicherter Übungstausch genauso aussieht und ein Lesefehler die Quelle zurückschriebe. Karte und Uhr nutzen denselben Verlaufs-Cache je Training und Übungs-IDs.
6. **Anpassen während „Satz erledigt“:** Die Befehlsschlange kennt Training und Satz des laufenden Befehls; nur dieser Satz ist gesperrt.
7. **Entsperren:** Neben der Systemmeldung wecken `willEnterForeground` und `didBecomeActive` eine Prüfung von `isProtectedDataAvailable`. Beobachtet wird vor der ersten Prüfung, damit kein Ereignis dazwischen verloren geht. Am Gerät ist kein Ausbleiben der Meldung belegt; das ist eine Absicherung.

## Risks / Trade-offs

- Die Pause beginnt um die Dauer des lokalen Speicherns später → wenige Millisekunden, dafür nie ohne gespeicherten Satz.
- Swift-Änderungen baut und testet erst die PR-CI.
