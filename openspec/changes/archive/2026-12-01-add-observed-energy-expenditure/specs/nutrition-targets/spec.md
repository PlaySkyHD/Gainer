## ADDED Requirements

### Requirement: Zufuhr eines Ernährungstags

Der Server MUST die Zufuhr eines lokalen Tags für den beobachteten Gesamtumsatz genau einmal wählen: Tagebuch-Einträge haben Vorrang, die Kalorien des Check-ins gelten nur ohne Tagebuch-Einträge; beide werden nie addiert. Tage ohne Daten MUST als nicht beobachtet gelten, nicht als 0 kcal.

#### Scenario: Tagebuch und Check-in am selben Tag

- **GIVEN** ein Tag mit 2.000 kcal im Tagebuch und 3.000 kcal im Check-in
- **WHEN** die Zufuhr des Tages gewählt wird
- **THEN** zählen 2.000 kcal aus dem Tagebuch

### Requirement: Vollständige Ernährungstage

Der Server MUST einen Tag nach `nutrition-complete-day-v1` als vollständig werten: ein Tagebuch-Tag mit Einträgen in mindestens 2 verschiedenen Mahlzeiten und kcal ab 50 % des Tagesziels, ein Check-in-Tag mit kcal ab 50 % des Tagesziels. Das Tagesziel folgt dem Ziel eines Tages einschließlich Ruhetag-Ziel; ohne Zielversion gelten 1.200 kcal.

#### Scenario: Eine Mahlzeit

- **GIVEN** ein Tag mit 2.500 kcal, alle im Mittagessen, und ein Ziel von 2.400 kcal
- **WHEN** der Tag bewertet wird
- **THEN** ist er nicht vollständig

#### Scenario: Ruhetag-Ziel

- **GIVEN** eine Zielversion mit 3.000 kcal und Ruhetag-Ziel 2.000 kcal und ein als Ruhetag festgelegter Tag mit 1.100 kcal in zwei Mahlzeiten
- **WHEN** der Tag bewertet wird
- **THEN** ist er vollständig, weil 1.100 kcal mindestens 50 % von 2.000 kcal sind

### Requirement: Beobachteter Gesamtumsatz

Der Server MUST den Gesamtumsatz nach `tdee-observed-v1` aus 28 lokalen Tagen bis einschließlich `through` schätzen, ohne Angabe bis gestern; ein Tag nach heute MUST abgelehnt werden. Mit mindestens 14 vollständigen Tagen und 8 Wiegetagen gilt `observed = Ø kcal der vollständigen Tage − kgPerDay · Energiedichte`, `kgPerDay` aus dem OLS-Trend `weight-trend-ols-v1`, Energiedichte 5.500 kcal/kg bei Zunahme, sonst 7.700 kcal/kg. Fixture: `observed-tdee.json`.

#### Scenario: Zunahme

- **GIVEN** 26 vollständige Tage mit Ø 2.810 kcal, ein Trend von +0,31 kg pro Woche und ein Formelwert von 2.587 kcal
- **WHEN** der Umsatz geschätzt wird
- **THEN** ist die Energiedichte 5.500 kcal/kg, der beobachtete Wert etwa 2.566 kcal, die Gewichtung 0,69 und der gemischte Wert etwa 2.573 kcal

#### Scenario: Flacher Trend

- **GIVEN** ausreichende Daten mit exakt gleichem Gewicht
- **WHEN** der Umsatz geschätzt wird
- **THEN** ist die Energiedichte 7.700 kcal/kg und der beobachtete Wert gleich der durchschnittlichen Zufuhr

### Requirement: Mischung mit dem Formelwert

Der Server MUST mit `w = clamp((vollständigeTage − 14) / 14, 0, 1) · 0,8` zu `blended = formula · (1 − w) + observed · w` mischen, ohne Formelwert `blended = observed`. Formelwert ist `results.formulaTdeeKcal` der am Fensterende geltenden berechneten Zielphase; ein gemischter Wert MUST NOT als Formel dienen. Ohne berechnete Phase rechnet der Server `kcal-calc-v1` aus persönlichen Daten, neuestem Gewicht und Aktivitätsvorschlägen; fehlt etwas, ist der Formelwert leer.

#### Scenario: Gemischtes Ziel übernommen

- **GIVEN** eine berechnete Zielphase, deren `tdeeKcal` bereits gemischt ist und deren `formulaTdeeKcal` 2.587 kcal beträgt
- **WHEN** der Umsatz erneut geschätzt wird
- **THEN** ist der Formelwert 2.587 kcal, nicht der gemischte Wert

### Requirement: Fehlende oder ungültige Schätzung

Unter den Mindestdaten oder bei einem beobachteten Wert ≤ 0 MUST `observedTdeeKcal` und `blendedTdeeKcal` leer sein, mit den Gründen `notEnoughCompleteDays`, `notEnoughWeighIns` oder `invalidObservedEstimate`; der Formelwert bleibt verfügbar. Gerundet wird erst bei der Ausgabe.

#### Scenario: Zu wenige Tage

- **GIVEN** 13 vollständige Tage oder 7 Wiegetage im Fenster
- **WHEN** der Umsatz geschätzt wird
- **THEN** sind beobachteter und gemischter Wert leer, mit `notEnoughCompleteDays` bzw. `notEnoughWeighIns`
- **AND** der Formelwert bleibt verfügbar

### Requirement: Gesamtumsatz der Vorwoche und Zugriff

Das 7 Tage früher endende Fenster MUST unabhängig gleich berechnet und als `previousWeek` geliefert werden. `GET /api/v1/insights/energy-expenditure` und das MCP-Tool `get_energy_expenditure` MUST dasselbe Ergebnis liefern und nur Daten des angemeldeten Nutzers verwenden.

#### Scenario: Zwei Nutzer

- **GIVEN** Nutzer A und B mit eigenen Ernährungstagen und Check-ins
- **WHEN** Nutzer A den Endpunkt oder `get_energy_expenditure` aufruft
- **THEN** fließen nur die Daten von A ein
