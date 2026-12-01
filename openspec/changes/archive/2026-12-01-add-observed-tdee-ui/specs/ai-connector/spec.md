## MODIFIED Requirements

### Requirement: Vorschau berechneter Ziele über MCP

`preview_nutrition_targets` MUST ohne zu speichern wie die App aus Profil, neuestem Check-in, aktivem Körperziel und Aktivitätsvorschlägen rechnen (Genau, moderat, 2,0 g/kg; Europe/Berlin), mit beobachtetem Gesamtumsatz bis gestern gemischt wie die App, und Herleitung, Begründung, Vorschlags-Herleitung und `observedExpenditure` liefern. Die Tool-Argumente überschreiben die Eingaben. Fehlende oder ungültige Angaben und Alter unter 18 ergeben einen Tool-Fehler, der den Weg nennt.

#### Scenario: Vorschau mit vollständigen Daten
- **GIVEN** Nutzer A mit den Daten aus Fall 4 des Rechners und acht Krafttrainings von 75 Minuten in 28 Tagen, Nutzer B mit eigenen Daten
- **WHEN** die verbundene App von Nutzer A die Vorschau mit Alltagsstufe `sedentary` aufruft
- **THEN** nennt sie 2.730 und 3.138 kcal, das eigene Körperziel und „8 Krafttrainings in 4 Wochen, Ø 75 min“, ohne Daten von B
- **AND** ohne genug Ernährungstage nennt `observedExpenditure` den Grund `notEnoughCompleteDays`

#### Scenario: Gemischte Vorschau
- **GIVEN** Nutzer A mit genug vollständigen Tagen und Wiegungen für einen beobachteten Wert
- **WHEN** die Vorschau berechnet und danach übernommen wird
- **THEN** sind die Ziele dieselben, die die App mit derselben Schätzung rechnet, `formulaResults` bleiben die reine Formel, und die gespeicherte Herleitung gleicht der Vorschau

#### Scenario: Herkunft überschriebener Einheiten
- **GIVEN** `sessions` mit der vorgeschlagenen und einer zusätzlichen Einheit
- **WHEN** die Vorschau berechnet wird
- **THEN** ist die erste `suggested`, die zweite `manual`

#### Scenario: Fehlende Angaben
- **WHEN** Profilfelder, ein aktives Körperziel oder ein Gewicht fehlen
- **THEN** nennt der Fehler die Profilfelder, das Körperziel oder den Check-in, beim Gewicht nicht das Profil
- **AND** ohne Alltagsvorschlag wird `dailyActivityLevel` verlangt, im Schnell-Modus `palLevel`
