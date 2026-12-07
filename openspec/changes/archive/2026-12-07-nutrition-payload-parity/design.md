# Design

## Ansatz

Der Test arbeitet ausschließlich über öffentliche Wege: Modell → `toJson()` → vollständiger Body (`nutrition-day`, `nutrition-day-template`, `reusable-meal`) → `SyncPayloadCodec.serverPayload(mutation, body, baseVersion)` sowie `SyncPayloadCodec.serverOperation`. Keine Kopie privater Codec-Funktionen, keine Datenbank, kein Netzwerk.

## Zuordnung

Eine Tabelle je Modell beschreibt jeden serialisierten Modellschlüssel:

- direkt (gleicher Name, tiefer Wertvergleich; `source` als vollständiges Objekt),
- verschachtelt `per100Grams.<name>` → `<name>Per100Grams` (gemeinsame Tabelle für beide Modelle),
- Auslassung `totals` (Server rechnet aus Menge und Nährwerten) – einzige fachliche Auslassung, Begründung steht einmal in der Tabelle.

Der Helfer flacht das Modell-JSON zu Pfaden ab (`per100Grams.fiberGrams`), bildet jeden Pfad über die Tabelle ab und scheitert bei unbekannten Pfaden mit dem Feldpfad. Er prüft, dass die erwartete Schlüsselmenge genau der Payload-Schlüsselmenge entspricht und die Werte gleich sind. Gegen vollständig befüllte Fixtures müssen alle Tabellenregeln genutzt werden (sonst verwaiste Regel). Bei Minimalfällen dürfen nur ausdrücklich optionale Abbildungen fehlen.

Der Helfer liefert seine Abweichungen als Liste, damit Negativfälle (synthetischer unbekannter Top-Level-/Nährwertschlüssel, veränderter Payload-Wert) prüfbar sind, ohne einen fehlschlagenden Test zu benötigen.

## Optionale Werte

`brand`, `source` und Protein/Kohlenhydrate/Fett dürfen als `null` im Payload stehen; Salz/Ballaststoffe/Koffein, Stückwerte und `localTime` fehlen bei fehlendem oder `null`-Wert. Gesetzte 0-Werte für optionale Nährstoffe bleiben 0. Ältere JSON-Formen (fehlend vs. explizit `null`) werden über `fromJson` erzeugt und wieder serialisiert.
