# Proposal

## Why

Der UI-Audit des Bereichs Ernährung fand stille Aktionen, Wege, die erst nach Scan oder Foto scheitern, destruktive Aktionen ohne Rückfrage und eigene Tippflächen ohne Druck-Feedback oder VoiceOver-Zugang. Die gemeinsamen Bausteine aus „add-interaction-feedback“ werden hier angewendet.

## What Changes

- Erfolge und Löschungen bestätigt eine kurze Pille mit Haptik und VoiceOver-Ansage statt einer bleibenden Karte im Tagebuch; Texte ohne Fachbegriffe („Eintrag gesichert.“).
- Barcode, Mahlzeit schätzen und Etikett sind ohne Online-Anbindung gesperrt und nennen den Grund. Ein Barcode-Treffer ist spürbar.
- Rückfragen: Gericht archivieren, Wasser auf 0 ml zurücksetzen, Schätzung verwerfen, ungesicherte Änderungen in Eintrag, Gericht, Vorlage und Etikettprüfung. Diese Editoren öffnen modal; „Sichern“ zeigt den Ladezustand.
- Archivierte Gerichte verschwinden aus der Liste.
- „Mehrere hinzufügen“ steht auch als Zeile im Hinzufügen-Sheet; langes Drücken bleibt.
- Zeilen mit Kontext-Sheet, „+ Hinzufügen“, Tageskarte, Durchschnitt und Tagesart-Chip geben Druck-Feedback, haben 44 pt und erreichen langes Drücken per VoiceOver. Tagesvorlagen bekommen ein Kontext-Sheet.
- VoiceOver: Auswahlzustand der Salz- und Tagesart-Auswahl, Umordnen per Aktion „Nach oben/unten“, Label des Anzahl-Felds, „Zurück“ statt „Optionen“, Durchschnitt ohne „Ø“.
- Große Schrift: Makros der Tageskarte stehen ab Textgröße 1,25 untereinander in voller Größe.
- Fehler zeigen `GainerErrorText` nahe der Aktion; Ziel-Fehler stehen rot am Feld.

## Capabilities

### Modified Capabilities

- `meal-tracking`: neue Anforderungen „Rückmeldung im Ernährungstag“, „Online-Wege nur mit Anbindung“, „Verwerfen und Zurücksetzen mit Rückfrage“; geändert „Mehrere hinzufügen“.
- `reusable-meals`: neue Anforderung „Gericht archivieren mit Rückfrage“.
- `nutrition-day-templates`: neue Anforderung „Kontext-Sheet einer Vorlage“.

## Impact

Nur App, nur `lib/ui/features/nutrition` und die Tests unter `test/ui/nutrition`. Kein Server, keine Daten, keine neuen Inhalte für den MCP-Server.
