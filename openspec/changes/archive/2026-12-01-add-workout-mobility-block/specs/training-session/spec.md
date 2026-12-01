## ADDED Requirements

### Requirement: Dehnen & Mobilität im Training

Ein Krafttraining SHALL am Ende einen Block „Dehnen & Mobilität“ mit höchstens 50 Einträgen aus dem Mobilitätskatalog besitzen können, auch mehrfach dieselbe Übung. Ein Eintrag MUST ID, vorhandene Katalog-ID, Position, Dauer von 5 bis 1.800 Sekunden und das aus dem Katalog kopierte „je Seite“ haben; bei „je Seite“ gilt die Dauer je Seite. Einträge sind keine Sätze; eigenständige Mobilitätseinheiten gehören nicht dazu.

#### Scenario: Eintrag hinzufügen
- **GIVEN** ein laufendes Training
- **WHEN** der Nutzer in der Karte „Dehnen & Mobilität“ „Übung hinzufügen“ wählt und im Auswahl-Sheet (Segment nach Art, Suche, Regionen-Filter) eine Dehnung mit 30 s Standarddauer und „je Seite“ wählt
- **THEN** steht der Eintrag mit Name, „30 s“ und „je Seite“ in der Karte

#### Scenario: Dauer ändern und Eintrag löschen
- **GIVEN** ein Eintrag mit 30 s
- **WHEN** der Nutzer die Dauer mit dem Stepper um 15 s erhöht und danach einen anderen Eintrag nach links wischt und löscht
- **THEN** zeigt der Eintrag 45 s, und der andere Eintrag ist entfernt
- **AND** der Stepper bleibt zwischen 5 s und 1.800 s

#### Scenario: Ungültige Dauer
- **WHEN** ein Training mit einem Mobilitätseintrag von 3 s oder mit einer unbekannten Katalog-ID gespeichert wird
- **THEN** lehnt der Server es mit einem Feldfehler ab und behält den vorherigen Stand

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Eintrag mit „je Seite“
- **WHEN** die Karte „Dehnen & Mobilität“ angezeigt wird
- **THEN** läuft keine Zeile über

### Requirement: Timer für Mobilitätseinträge

Ein Mobilitätseintrag SHALL über „Timer“ einen Countdown seiner Dauer mit der vorhandenen Timer-Komponente starten. Bei „je Seite“ MUST der Countdown zwei Phasen gleicher Dauer laufen, mit Haptik beim Seitenwechsel. Es entsteht keine neue Live Activity.

#### Scenario: Zwei Phasen je Seite
- **GIVEN** ein Eintrag mit 30 s je Seite
- **WHEN** der Nutzer „Timer“ startet
- **THEN** läuft zuerst ein Countdown von 30 s für die erste Seite, danach mit Haptik einer von 30 s für die zweite Seite

#### Scenario: Eine Phase ohne Seiten
- **GIVEN** ein Eintrag mit 60 s ohne „je Seite“
- **WHEN** der Nutzer „Timer“ startet
- **THEN** läuft genau ein Countdown von 60 s

### Requirement: Mobilitätseinträge synchronisieren

Die App SHALL die Mobilitätseinträge eines Trainings im Feld `mobilityEntries` senden und empfangen. Fehlt das Feld oder ist es `null`, MUST der Server die gespeicherten Einträge unverändert lassen (ältere Apps); eine leere Liste MUST alle Einträge löschen, eine Liste MUST sie ersetzen. Der Server MUST das Löschen vor dem Einfügen speichern, beides in einer Transaktion, damit gleiche IDs und Positionen beim Ersetzen keinen Konflikt auslösen. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Zwischen zwei Geräten
- **GIVEN** Gerät A speichert ein Training mit drei Mobilitätseinträgen
- **WHEN** Gerät B synchronisiert
- **THEN** zeigt Gerät B dieselben drei Einträge in derselben Reihenfolge und mit derselben Dauer

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Training mit zwei Mobilitätseinträgen auf dem Server
- **WHEN** eine ältere App den Titel ändert und `mobilityEntries` nicht sendet
- **THEN** bleiben beide Einträge erhalten, und der neue Stand enthält sie

#### Scenario: Leere Liste
- **GIVEN** ein Training mit zwei Mobilitätseinträgen
- **WHEN** die App das Training mit leerer Liste `mobilityEntries` speichert
- **THEN** hat das Training keine Mobilitätseinträge mehr

#### Scenario: Einträge umordnen
- **GIVEN** ein Training mit Einträgen A und B
- **WHEN** die App dieselben Einträge mit gleichen IDs in der Reihenfolge B, A speichert
- **THEN** speichert der Server die neue Reihenfolge ohne Konflikt

### Requirement: Dehnen & Mobilität in Detail und Verlauf

Trainingsdetail und Tagebuch SHALL einen vorhandenen Block „Dehnen & Mobilität“ mit Anzahl der Einträge und Gesamtdauer zeigen. Die Gesamtdauer MUST die Dauer bei „je Seite“ doppelt zählen und wird in ganzen Minuten gezeigt (kaufmännisch gerundet, mindestens 1 min). Das Detail SHALL zusätzlich jeden Eintrag mit Name und Dauer zeigen. Der Kalender zeigt nichts zusätzlich. Ohne Einträge entfällt der Block.

#### Scenario: Zusammenfassung im Tagebuch
- **GIVEN** ein abgeschlossenes Training mit sechs Mobilitätseinträgen von zusammen 420 s
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** zeigt die Zeile des Trainings „Dehnen & Mobilität · 6 Übungen · 7 min“
