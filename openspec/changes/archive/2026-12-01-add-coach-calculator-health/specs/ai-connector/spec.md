## MODIFIED Requirements

### Requirement: Vorschau berechneter Ziele über MCP

`preview_nutrition_targets` MUST ohne zu speichern wie die App aus Profil, neuestem Check-in, aktivem Körperziel und Aktivitätsvorschlägen rechnen (Genau, moderat, 2,0 g/kg; Tage in Europe/Berlin) und Herleitung, Begründung und Vorschlags-Herleitung liefern. Jedes Argument überschreibt einen Wert; `apply_calculated_nutrition_targets` nimmt dieselben. Ohne Vorschlag gilt die Stufe des aktuellen berechneten Ziels (`previousTarget`). Alle fehlenden Angaben MUST in einem Tool-Fehler mit Weg stehen.

#### Scenario: Vorschau mit vollständigen Daten
- **GIVEN** Nutzer A mit den Daten aus Fall 4 des Rechners und acht Krafttrainings von 75 Minuten in 28 Tagen, Nutzer B mit eigenen Daten
- **WHEN** die verbundene App von Nutzer A die Vorschau mit Alltagsstufe `sedentary` aufruft
- **THEN** nennt sie 2.730 und 3.138 kcal, das eigene Körperziel und „8 Krafttrainings in 4 Wochen, Ø 75 min“, ohne Daten von B

#### Scenario: Herkunft überschriebener Einheiten
- **GIVEN** `sessions` mit der vorgeschlagenen und einer zusätzlichen Einheit
- **WHEN** die Vorschau berechnet wird
- **THEN** ist die erste `suggested`, die zweite `manual`

#### Scenario: Fehlende Angaben
- **WHEN** Profilfelder, ein aktives Körperziel, ein Gewicht und ein Alltagsvorschlag fehlen
- **THEN** nennt ein Fehler die Profilfelder, das Körperziel, den Check-in und `dailyActivityLevel`, jeweils mit dem Weg
- **AND** im Schnell-Modus ohne vorheriges Ziel wird `palLevel` verlangt

#### Scenario: Stufe aus dem aktuellen Ziel
- **GIVEN** ein heute gültiges berechnetes Ziel mit Alltagsstufe `sedentary` und zu wenige Schritttage
- **WHEN** die Vorschau ohne `dailyActivityLevel` aufgerufen wird
- **THEN** rechnet sie mit `sedentary` und der Herkunft `previousTarget`

## ADDED Requirements

### Requirement: Tempo und Zieldauer in der Vorschau

Die Vorschau MUST `pace` liefern (Prozent des Gesamtumsatzes, Anpassung in kcal, kg und % Körpergewicht je Woche, mit Vorzeichen) und, außer beim Halten, `goalProjection`: verbleibendes Gewicht zum Zielgewicht des Körperziels und Wochen als Spanne, Minimum bei 10 % höherem, Maximum bei 10 % niedrigerem echtem Umsatz. Über 104 Wochen oder ohne Defizit bleibt das Maximum offen. Ein Datum MUST NOT genannt werden.

#### Scenario: Eigenes Tempo von 25 %
- **GIVEN** Nutzer A mit 81,5 kg, Ziel 76 kg und 2.486 kcal Gesamtumsatz
- **WHEN** die Vorschau mit `ratePercent` 25 aufgerufen wird
- **THEN** nennt `pace` −621 kcal, −0,565 kg und −0,69 % Körpergewicht je Woche und `goalProjection` 7 bis 17 Wochen

### Requirement: Szenarien in der Vorschau

`scenarios` (höchstens 6, je `rate` oder `ratePercent`) MUST mit denselben Eingaben wie die Hauptrechnung gerechnet werden, jedes mit Zielen, `pace`, `goalProjection` und Warnungen. Ein Szenario, das nicht gerechnet werden kann, MUST seinen Fehler tragen, ohne den Aufruf scheitern zu lassen.

#### Scenario: Vergleich mit einem Tempo über der Grenze
- **WHEN** die Vorschau mit den Szenarien `fast` und `ratePercent` 40 aufgerufen wird
- **THEN** hat `fast` Ziele und die Warnung `fastRate`, und das Szenario 40 trägt nur den Fehler mit dem höchsten passenden Wert

### Requirement: Fettfreie Masse in der Vorschau

Mit `bodyFatPercent` MUST die Vorschau `leanMass` liefern: Körperfett, fettfreie Masse, Eiweiß je kg fettfreier Masse und den Vergleichswert Katch-McArdle. Die Ziele folgen weiter Mifflin-St Jeor; die Herkunft des Körperfetts ist `manual`.

#### Scenario: Körperfett von der Waage
- **GIVEN** 81,5 kg und `bodyFatPercent` 23
- **WHEN** die Vorschau berechnet wird
- **THEN** nennt `leanMass` 62,8 kg fettfreie Masse, und `inputOrigins.bodyFatPercent` ist `manual`

#### Scenario: Körperfett aus dem Check-in
- **GIVEN** der neueste Check-in der letzten 90 Tage hat 22,5 % Körperfett
- **WHEN** die Vorschau ohne `bodyFatPercent` aufgerufen wird
- **THEN** rechnet sie mit 22,5 %, Herkunft `checkIn`, und `bodyFatCheckInDate` nennt den Tag

### Requirement: Tagesaktivität in den Check-ins über MCP

`list_check_ins` MUST je lokalem Tag eine Zeile liefern, wenn es einen Check-in oder Tagesaktivität aus Apple Health gibt: Gewicht (ohne Check-in null), Werte des Check-ins, Schritte (der höhere Wert beider Quellen) und aktive Energie. Tage ohne beides fehlen; null heißt keine Daten, nie 0. Aktive Energie MUST NOT in Kalorienziele einfließen.

#### Scenario: Tag ohne Gewicht
- **GIVEN** Nutzer A hat für gestern 9.200 Schritte und 480 kcal aktive Energie aus Apple Health, aber keinen Check-in; Nutzer B hat eigene Tage
- **WHEN** die verbundene App von Nutzer A `list_check_ins` aufruft
- **THEN** enthält die Antwort gestern mit `weightKg` null, 9.200 Schritten und 480 kcal, ohne Daten von B

### Requirement: Herkunft in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` MUST `source` (`healthKit` für aus Apple Health importierte Einheiten, sonst leer) und `sourceName` liefern.

#### Scenario: Importierte Einheit
- **GIVEN** eine aus Apple Health importierte Crosstrainer-Einheit der Apple Watch
- **WHEN** die App `list_cardio_sessions` aufruft
- **THEN** hat sie `source` `healthKit` und den Namen der Quelle
