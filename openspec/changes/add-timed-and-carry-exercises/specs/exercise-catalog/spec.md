## ADDED Requirements

### Requirement: Halte- und Trageübungen im Basiskatalog

Statische Halteübungen des Basiskatalogs (etwa Unterarmstütz, Seitstütz, L-Sit, Handstand, Front Lever) MUST den Typ „auf Zeit“ tragen, der Unterarmstütz mit Zusatzgewicht „auf Zeit mit Gewicht“, Farmer's Walk und einarmiges Überkopftragen „Tragen“. Übungen mit Bewegung im Stütz bleiben bei Wiederholungen. Der Wechsel MUST NOT gespeicherte Sätze oder den Übungstyp gespeicherter Trainings ändern.

#### Scenario: Altes Training nach dem Wechsel
- **GIVEN** ein Training vor dem Wechsel enthält einen Unterarmstütz mit 60 Wiederholungen
- **WHEN** der Nutzer es nach dem Wechsel öffnet
- **THEN** zeigt es weiter 60 Wiederholungen und kein Sekundenfeld

### Requirement: Katalog für ältere Apps

Der Katalog-Endpunkt SHALL neue Übungstypen nur an Apps liefern, die mindestens `SyncProtocol.TimedSetsVersion` angeben. Sonst MUST er „auf Zeit“ als reines Körpergewicht, „auf Zeit mit Gewicht“ als Körpergewicht mit Zusatzlast und „Tragen“ als Kraft liefern.

#### Scenario: App ohne Angabe
- **GIVEN** eine ältere App, die keine Protokollversion mitschickt
- **WHEN** sie den Katalog lädt
- **THEN** enthält er dieselben Übungen, der Unterarmstütz ist reines Körpergewicht, und kein Typ ist ihr unbekannt

## MODIFIED Requirements

### Requirement: Übungstypen

Jede Übung MUST genau einen Übungstyp besitzen. Das System SHALL die Typen Kraft (Gewicht × Wiederholungen), Körpergewicht mit Zusatzlast, reines Körpergewicht, assistiert (Unterstützungsgewicht × Wiederholungen), auf Zeit (Dauer), auf Zeit mit Gewicht (Dauer, Zusatzgewicht freiwillig) und Tragen (Gewicht mit Strecke oder Dauer) anbieten. Unbekannte Typen aus dem Sync MUST abgelehnt und nicht still umgedeutet werden.

#### Scenario: Eingabefelder nach Typ
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** sie in einem Training angezeigt wird
- **THEN** enthält die Satzzeile nur ein Wiederholungsfeld und kein Gewichtsfeld

#### Scenario: Assistiertes Gewicht
- **GIVEN** eine assistierte Klimmzugübung
- **WHEN** der Nutzer 20 kg Unterstützung und 8 Wiederholungen einträgt
- **THEN** wird der Satz als 20 kg Unterstützung angezeigt und in Kennzahlen als Entlastung vom Körpergewicht behandelt

#### Scenario: Felder für Tragen
- **GIVEN** eine Übung vom Typ Tragen
- **WHEN** sie in einem Training angezeigt wird
- **THEN** enthält die Satzzeile Felder für Gewicht, Meter und Sekunden und keines für Wiederholungen

### Requirement: Eigene Übungen

Der Nutzer SHALL eigene Übungen mit Name (1–160 Zeichen), Typ, Muskeln, Notiz sowie optionalem Körpergewichts- und Zusatzgewichtsfaktor anlegen, bearbeiten und archivieren können. Eigene Übungen MUST nur für ihren Eigentümer sichtbar sein.

#### Scenario: Eigene Übung offline anlegen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer die Übung „Landmine Press“ vom Typ Kraft anlegt
- **THEN** ist sie sofort mit stabiler ID lokal auswählbar und wird später synchronisiert

#### Scenario: Typ einer verwendeten Übung ändern
- **GIVEN** eine eigene Übung mit erfassten Sätzen in früheren Trainings
- **WHEN** der Nutzer ihren Typ ändert
- **THEN** warnt die App, dass bestehende Sätze nach dem neuen Typ ausgewertet werden, und speichert erst nach Bestätigung

#### Scenario: Typ mit anderer Messart
- **GIVEN** eine eigene Übung mit erfassten Sätzen in Wiederholungen
- **WHEN** der Nutzer ihren Typ auf „Auf Zeit“ ändert
- **THEN** sagt die App vor dem Speichern, dass bestehende Sätze ihre Werte und Einheiten behalten, und die Statistik zeigt beides getrennt

#### Scenario: Archivierte Übung in der Historie
- **GIVEN** eine eigene Übung wird in früheren Trainings und einem Plan verwendet
- **WHEN** der Nutzer sie archiviert
- **THEN** wird sie für neue Trainings nicht mehr angeboten, bleibt aber in Historie, Plan und Statistiken auflösbar
