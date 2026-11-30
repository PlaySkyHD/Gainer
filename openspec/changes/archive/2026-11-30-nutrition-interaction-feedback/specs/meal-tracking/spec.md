## ADDED Requirements

### Requirement: Rückmeldung im Ernährungstag

Hinzufügen, Sichern, Übernehmen, Entfernen und Archivieren SHALL kurz bestätigt werden: eine Pille oben, die von selbst verschwindet, Haptik und eine VoiceOver-Ansage. Die Bestätigung MUST NOT als bleibende Karte im Tagebuch stehen. Hinweise eines Werkzeugs (etwa „Keine Treffer“) SHALL im Hinzufügen-Sheet beim Werkzeug stehen. Ein Barcode-Treffer SHALL spürbar sein, „nicht gefunden“ als Warnung.

#### Scenario: Eintrag hinzugefügt
- **GIVEN** das Hinzufügen-Sheet zeigt „Salz hinzufügen“ mit „Teelöffel“
- **WHEN** der Nutzer „Salz hinzufügen“ tippt
- **THEN** schließt das Sheet, oben erscheint kurz „„Salz“ hinzugefügt.“ mit leichter Haptik und die Pille verschwindet nach etwa 1,5 Sekunden

#### Scenario: Eintrag gelöscht
- **GIVEN** ein Eintrag im Frühstück
- **WHEN** der Nutzer ihn nach links wischt und das Löschen bestätigt
- **THEN** erscheint kurz „Eintrag entfernt.“ mit Lösch-Haptik

### Requirement: Online-Wege nur mit Anbindung

Ohne Online-Anbindung MUST das Hinzufügen-Sheet „Barcode“, „Mahlzeit schätzen“ und „Etikett erfassen“ gesperrt zeigen und als Grund „Braucht Internet.“ nennen. Die zugehörigen Buttons MUST gesperrt sein, damit kein Scan und kein Foto erst danach scheitert.

#### Scenario: Ohne Anbindung
- **GIVEN** der Nutzer ist ohne Online-Anbindung angemeldet
- **WHEN** er das Hinzufügen-Sheet öffnet
- **THEN** sind „Barcode“, „Mahlzeit schätzen“ und „Etikett erfassen“ blass, nicht tippbar und zeigen „Braucht Internet.“; „Lebensmittel suchen“ bleibt verfügbar

### Requirement: Verwerfen und Zurücksetzen mit Rückfrage

Schließt der Nutzer „Eintrag bearbeiten“, „Gericht bearbeiten“, „Vorlage bearbeiten“ oder „Vorschlag prüfen“ mit ungesicherten Änderungen, SHALL die App „Änderungen verwerfen?“ (beim Vorschlag „Vorschlag verwerfen?“) fragen; ohne Änderungen schließt sie sofort. Diese Editoren SHALL modal von unten öffnen, und „Sichern“ SHALL während des Speicherns einen Ladezustand zeigen. „Auf 0 ml zurücksetzen“ und „Schätzung verwerfen“ SHALL rot sein und vorher nachfragen.

#### Scenario: Bearbeitung mit Änderung schließen
- **GIVEN** der Nutzer hat in „Eintrag bearbeiten“ den Namen geändert
- **WHEN** er auf X tippt und in der Rückfrage „Abbrechen“ wählt
- **THEN** bleibt die Seite mit seiner Eingabe offen

#### Scenario: Wasser zurücksetzen
- **GIVEN** das Sheet „Wasser“ zeigt 600 ml
- **WHEN** der Nutzer „Auf 0 ml zurücksetzen“ tippt
- **THEN** fragt die App „Wasser zurücksetzen?“ und setzt erst nach „Zurücksetzen“ auf 0 ml

## MODIFIED Requirements

### Requirement: Mehrere hinzufügen

Langes Drücken auf „Hinzufügen“ einer Mahlzeit oder auf das Plus der Ernährung SHALL „Mehrere hinzufügen“ anbieten. Die Startseite des Hinzufügen-Sheets SHALL zusätzlich eine Zeile „Mehrere hinzufügen“ zeigen, und VoiceOver SHALL die Aktion an „Hinzufügen“ einer Mahlzeit finden. In diesem Modus SHALL das Sheet nach jedem erfolgreichen Eintrag offen bleiben, Suche, Treffer und Menge leeren und den Eintrag bestätigen. Ein Haken im Kopf SHALL das Sheet schließen.

#### Scenario: Zwei Lebensmittel zum Mittagessen
- **GIVEN** der Nutzer drückt lange auf „Hinzufügen“ beim Mittagessen und wählt „Mehrere hinzufügen“
- **WHEN** er nacheinander „Hafer Flocken“ und „Banane roh“ über die Suche übernimmt
- **THEN** enthält das Mittagessen beide Einträge, das Sheet ist noch offen und das Suchfeld leer

#### Scenario: Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ offen
- **WHEN** der Nutzer den Haken antippt
- **THEN** schließt das Sheet

#### Scenario: Ohne langes Drücken
- **GIVEN** das Hinzufügen-Sheet zeigt die Startseite
- **WHEN** der Nutzer die Zeile „Mehrere hinzufügen“ tippt
- **THEN** wechselt das Sheet in den Modus „Mehrere hinzufügen“ mit Haken im Kopf
