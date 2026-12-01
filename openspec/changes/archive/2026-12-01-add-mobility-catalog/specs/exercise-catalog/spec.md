## ADDED Requirements

### Requirement: Mobilitätskatalog

Das System SHALL neben dem Kraftkatalog einen eigenen, nur lesbaren Katalog für Dehnen, Mobilität und Faszienrolle bereitstellen. Jeder Eintrag MUST eine stabile UUIDv5-ID, einen deutschen und einen englischen Namen, eine deutsche Anleitung, eine Art (Dehnen, Mobilität, Faszienrolle), Körperregionen, Equipment, „je Seite“ und eine Standarddauer in Sekunden haben.

#### Scenario: Eintrag ansehen
- **GIVEN** der Mobilitätskatalog der Version `2026.12.1-mobility`
- **WHEN** der Nutzer in der Übungsbibliothek das Segment „Dehnen & Mobilität“ öffnet und „Beinbeuger-Dehnung“ wählt
- **THEN** sieht er Anleitung, „je Seite“ und die Standarddauer von 30 Sekunden

#### Scenario: Stabile ID
- **GIVEN** der Dataset-Eintrag „1511“ (hamstring stretch)
- **THEN** hat der Katalogeintrag die UUIDv5 `0c4bab96-a5c1-58e1-bd9f-dc86e83e1a50`

### Requirement: Herkunft des Mobilitätskatalogs

Der Mobilitätskatalog MUST aus den Dehn-, Mobilitäts- und Faszienrollen-Einträgen des MIT-lizenzierten exercises-dataset ohne Medien bestehen. Cardio-, Plyometrie- und Konditionseinträge MUST fehlen. Jeder ausgelassene Eintrag MUST mit Grund in der Katalog-Notice stehen.

#### Scenario: Ausgelassener Eintrag
- **GIVEN** der Dataset-Eintrag „jump rope“
- **THEN** steht er nicht im Mobilitätskatalog, und die Notice nennt ihn mit Grund

### Requirement: Mobilitätskatalog getrennt vom Kraftkatalog

Mobilitätseinträge MUST NOT in Übungsauswahl, Alternativen, Muskelvolumen oder Statistik des Kraftkatalogs vorkommen. Der Endpunkt MUST nur angemeldeten Nutzern alle Einträge ohne Paging liefern.

#### Scenario: Keine Dehnung als Alternative
- **GIVEN** der Mobilitätskatalog enthält Waden-Dehnungen
- **WHEN** Alternativen für eine Wadenübung des Kraftkatalogs berechnet werden
- **THEN** kommt keine Dehnung vor

### Requirement: Suche und Filter im Mobilitätskatalog

Die Suche MUST jedes Suchwort im deutschen oder englischen Namen suchen; ein abschließendes „s“ bei Wörtern ab vier Zeichen ist optional. Die Liste MUST sich nach Art und Region filtern lassen. Die App MUST den Katalog nach dem ersten Laden auch offline anzeigen.

#### Scenario: Suche unter dem englischen Namen
- **GIVEN** der Eintrag „Beinbeuger-Dehnung“ mit englischem Namen „Hamstring Stretch“
- **WHEN** der Nutzer „hamstring“ oder „hamstrings“ in der App sucht oder `search_mobility_exercises` damit aufruft
- **THEN** erscheint der Eintrag in den Treffern

#### Scenario: Filter
- **WHEN** der Nutzer die Art „Faszienrolle“ und die Region „Rücken“ wählt
- **THEN** zeigt die Liste nur Faszienrollen-Einträge mit dieser Region

#### Scenario: Offline
- **GIVEN** der Katalog wurde einmal geladen und das Gerät ist offline
- **WHEN** der Nutzer das Segment öffnet
- **THEN** erscheint der gecachte Katalog
