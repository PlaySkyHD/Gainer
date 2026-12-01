## Context

#419 liefert je Fenster `observedTdeeKcal`, `observedWeight` (zwei Nachkommastellen) und `trendKgPerWeek`, unter `/api/v1/insights/energy-expenditure` (nicht `/api/insights/...` wie im Issue). `observedWeight` ist 1, wenn der Server keinen Formelwert hatte. Die Herleitung einer berechneten Zielphase (#416, #417, #418) trennt schon `formulaResults` und `results`.

## Goals / Non-Goals

**Goals:** gleiche Mischung in App und MCP, nachvollziehbare Herleitung, Hinweis nur nach zwei verfehlten Wochen.

**Non-Goals:** keine neue Schätzung in der App, keine Offline-Mischung, keine Server-Auswertung des Auslösers „Rate verfehlt“ (er bleibt wie das Aufschieben auf dem Gerät).

## Decisions

- **Mischung im Rechner.** `EnergyCalculator.calculate(input, observed)` rechnet zuerst die reine Formel und mischt auf den ungerundeten Zwischenwerten. Die App mischt immer neu mit den aktuellen Eingaben statt den `blendedTdeeKcal` des Servers zu übernehmen; bei gleicher Formelbasis ist das Ergebnis dasselbe bis auf die Rundung des beobachteten Werts. Hatte der Server keinen Formelwert (Gewicht 1), gilt das Gewicht von `tdee-observed-v1` nach der Zahl vollständiger Tage, denn die App rechnet ihre eigene Formel. Ungültig (`invalidInput`, Feld `observed`) ist ein beobachteter Wert ≤ 0 oder über 20.000 und ein Gewicht außerhalb 0 bis 1.
- **JSON.** Ohne Mischung bleibt die Ausgabe unverändert. Mit Mischung: Rechner `algorithmVersion, inputs, formulaResults, results, warnings, sources, observed`; Herleitung `…, rateTargetKgPerWeek, observed, inputOrigins, …`. `observed` = `algorithmVersion, windowFrom, windowThrough, completeDays, weighIns, observedTdeeKcal, observedWeight, formulaTdeeKcal, blendedTdeeKcal` (die letzten zwei ungerundet). Keine `previousWeek`, keine doppelten Eingaben. `rateTargetKgPerWeek` folgt der gemischten `adjustmentKcal`. Begründung: „· Verlauf 2.566 kcal (Anteil 69 %)“.
- **Lesen.** Eine gemischte Herleitung wird beim Lesen aus `inputs` und `observed` neu gerechnet (reine Funktion, dieselbe Version); so bleibt sie ohne zusätzliche gespeicherte Ziele vollständig.
- **Auslöser „Rate verfehlt“.** Erwartet = `rateTargetKgPerWeek` (beim Halten 0), Dichte nach gespeichertem Ziel (5.500 Aufbau, sonst 7.700), Gewicht der Berechnung. Vergleich `|trend − erwartet| > max(0,5 · |erwartet|, 0,0025 · kg)` in ganzen Zehntausendsteln, damit „genau 0,20“ nicht greift. Beide Fenster brauchen einen beobachteten Wert. Vorschlag `round10((erwartet − trend) · Dichte / 7)`, auf ±200 gedeckelt. Er reiht sich nach den bestehenden Gründen und vor die Routine-Prüfung ein, gilt erst nach der Ruhezeit von 14 Tagen und teilt das Aufschieben (Konto, Zielphase, Körperziel).
- **Anpassen.** Neue Version `Calculated` ab heute über `saveCalculatedTargets` mit derselben Herleitung: Formelbasis, Ergebnisse, Begrenzung, `userAdjustment` und Zieltempo bleiben. Beide Tagesziele = beim Berechnen übernommene Ziele + Summe aller Schritte, Eiweiß wie berechnet, Fett und Kohlenhydrate wie im Rechner (eigene Gramm entfallen). `observedAdjustments` hält die letzten vier Schritte, ältere `earlierObservedAdjustments` mit Anzahl und Summe. Die Begründung wird neu erzeugt und endet mit „· angepasst nach Verlauf +160“ (Summe). Die 8192-Byte-Grenze prüft wie bisher die Zielphase; der größte Fall der Fixture liegt bei etwa 3,8 KB.
- **App-Daten.** `EnergyCalculatorFeature` lädt die Schätzung über das Insights-Repository und hält sie je Tag im Speicher; Fehler ergeben null und werden nicht gespeichert, damit der nächste Aufruf es erneut versucht. Der Rechner lädt sie nach den übrigen Daten und rechnet bei Ankunft neu, ohne eigene Werte zu verwerfen.
- **MCP.** Der Planer liest dieselbe Schätzung wie der Endpunkt (bis gestern, Europe/Berlin), mischt mit derselben Regel und gibt in der Vorschau `observedExpenditure` mit Wert, Fenster, Gewicht und Gründen aus. Ohne Mindestdaten bleibt es bei der Formel samt Grund.

## Risks / Trade-offs

- Eigene Gramm gehen bei „Anpassen“ verloren → bewusst wie im Issue („Makros wie #414 neu berechnen“); die Vorversion behält sie.
- Gemischte Herleitungen hängen beim Lesen an der Rechner-Version → `algorithmVersion` ist Teil der Herleitung, eine neue Version braucht ohnehin einen neuen Leseweg.
