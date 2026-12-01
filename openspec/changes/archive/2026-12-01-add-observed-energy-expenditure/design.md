## Context

Issue #419 legt Algorithmus, Grenzen und Antwort fest. Vorhanden sind der OLS-Trend (`InsightAlgorithms.Weight`), die Ernährungsprojektion des Dashboards (Tagebuch vor Check-in), `DayTarget` mit automatischer Tagesart aus der Rhythmus-Projektion, der Rechner `kcal-calc-v1`, die Aktivitätsvorschläge und die gespeicherte Herleitung mit `results.formulaTdeeKcal` (#412–#415).

## Goals / Non-Goals

**Goals:** eine reine, per Fixture geprüfte Funktion; Endpunkt und MCP-Tool mit identischem Fenster und Inhalt; nur Daten des angemeldeten Nutzers.

**Non-Goals:** UI, Dart-Port, Vorschlag zur Neuberechnung (#420), Speichern des Ergebnisses.

## Decisions

- **Reine Funktion in `Gainer.Core/Insights/EnergyExpenditure.cs`.** Eingabe je Fenster: Tageszufuhr mit Anzahl verschiedener Mahlzeiten, Quelle und Tagesziel, Gewichte und Formelwert. Rechnung in `decimal`, Rundung nur in `ToFigures()` (kcal ganzzahlig, Trend und Gewichtung auf zwei Stellen, kaufmännisch).
- **Trend unrundet.** `InsightAlgorithms` erhält `WeightTrend` (Wiegetage und Steigung je Tag) mit derselben Tagesauswahl wie `Weight`; `Weight` nutzt sie weiter für den gerundeten Wochenwert. So bleibt `weight-trend-ols-v1` die einzige Trendlogik.
- **Mindestdaten zuerst.** Unter 14 vollständigen Tagen oder 8 Wiegetagen sind beobachteter und gemischter Wert null, beide Gründe können gleichzeitig stehen. Ist der beobachtete Wert ≤ 0, Grund `invalidObservedEstimate`. Mit beobachtetem Wert ohne Formelwert ist `blended = observed` und `observedWeight = 1`; ohne beobachteten Wert ist `observedWeight` null. Durchschnitt und Trend werden auch unter den Mindestdaten ausgegeben, sofern berechenbar (Trend ab 3 Wiegetagen wie im Dashboard).
- **Tagesziel.** Die geltende Zielversion je Tag über `DayTarget`: gewählte Tagesart des Ernährungstags, sonst automatische Tagesart der Rhythmus-Projektion. Die Projektion wird nur geladen, wenn eine Version ein Ruhetag-Ziel hat.
- **Formelwert je Fenster.** Maßgeblich ist die Zielversion am letzten Tag des Fensters. Bei `Calculated`: `results.formulaTdeeKcal`; sonst `results.tdeeKcal`, wenn `results` weder `tdeeSource = blended` noch ein Feld `observed…` enthält; sonst Neuberechnung aus den gespeicherten Eingaben (Geburtsdatum aus dem gespeicherten Alter am Fensterende). Ohne berechnete Version oder ohne verwertbare Herleitung rechnet der Server `kcal-calc-v1` im detaillierten Modus mit persönlichen Daten, dem neuesten Check-in-Gewicht bis zum Fensterende, den Aktivitätsvorschlägen für die 28 Tage bis zum Fensterende und dem Ziel „Halten“ (der Gesamtumsatz hängt nicht vom Ziel ab). Fehlt etwas oder lehnt der Rechner ab, ist der Formelwert null.
- **Abfrage in `InsightQueries`.** Eine Repeatable-Read-Transaktion lädt 35 Tage (beide Fenster): Ernährungstage mit Einträgen, Check-ins, Zielplan, Profil; Rhythmus-Projektion und Aktivitätsvorschläge kommen über die vorhandenen Abfrageklassen auf demselben Kontext. Der globale Query-Filter isoliert die Nutzer.
- **Endpunkt.** Bestehendes Präfix `/api/v1/insights` (das Issue nennt `/api/insights`; alle Insights-Routen tragen `v1`). Parameter `through` und `timeZone` wie beim Dashboard. Ohne `through` gilt gestern in der Zeitzone; ein Tag nach heute ergibt 400. MCP nutzt dieselbe Abfrage mit der Standard-Zeitzone, ohne `through` also dasselbe Fenster.
- **MCP in `GainerNutritionTools`**, weil dort die Ernährungs-Insights stehen.

## Risks / Trade-offs

- Mehrere Abfragen je Aufruf (Plan, Profil, Vorschläge, Projektion) → begrenzt auf 35 Tage, nur lesend.
- Der Rechner im Server-Pfad nutzt keinen Körperfettwert → wie die Vorschau über MCP; nur Vergleichswerte hängen davon ab.
