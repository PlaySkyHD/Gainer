## ADDED Requirements

### Requirement: Retro belegt Fremdwerkzeug-Verhalten im Vorschlag
Hängt ein Retro-Vorschlag vom Verhalten eines Fremdwerkzeugs oder einer Action ab, etwa `actions/upload-artifact`, `gh run download` oder `flutter test --update-goldens`, SHALL `retro` in Schritt 4 dieses Verhalten wie in `refinement-readiness.md` belegen: kurzer Lauf mit Befehl, Version und Ausgabe oder Doku-Stelle mit Version. Fehlt der Beleg, SHALL das Issue diesen Teil ausdrücklich als Hypothese kennzeichnen.

#### Scenario: Vorschlag mit belegtem Werkzeugverhalten
- **GIVEN** ein Retro-Vorschlag nennt `gh run download <run-id> -n goldens -D apps/mobile` und erwartet die Dateien an einem bestimmten Pfad
- **WHEN** retro den Vorschlag in Schritt 4 prüft
- **THEN** enthält das Issue einen kurzen Lauf mit Befehl, Version und Ausgabe oder die Doku-Stelle mit Version, die den Zielpfad belegt

#### Scenario: Werkzeugverhalten nicht belegbar
- **GIVEN** retro kann das angenommene Verhalten eines Fremdwerkzeugs weder per Lauf noch per Doku-Stelle belegen
- **WHEN** retro das Issue anlegt
- **THEN** kennzeichnet das Issue diesen Teil des Vorschlags ausdrücklich als Hypothese, statt ihn als unmittelbar anwendbar festzuschreiben
