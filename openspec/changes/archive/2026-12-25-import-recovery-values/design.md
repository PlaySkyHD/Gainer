## Context

Vorbild ist die Tagesaktivität (`DailyActivityDay`): feste ID je Konto und Tag, null heißt „keine Daten“, automatischer Lauf nach der gemeinsamen Health-Anfrage. Vollständige Herleitung mit Quellen: #1187.

## Decisions

- **Eigene Ressource statt neuer Felder.** Der Check-in verlangt ein Gewicht, und seine HRV kennt keine Methode. Neue Felder an der Tagesaktivität würden ältere Apps leeren.
- **SDNN im Feldnamen** (`HrvSdnnMs`). Vergleich und Bremse lesen Ruhepuls und HRV nur aus dieser Ressource; RMSSD kann nicht hineingeraten.
- **Schlaf als Dauer zwischen Zu Bett und Aufgestanden**, wie im Check-in und über dieselbe Auswertung `NativeSleepAnalysis.summarize`. So bleibt die Schwelle von 360 Minuten gleich. Grenze: Ein Nickerchen nach 18:00 verlängert die Nacht; ein Check-in korrigiert das.
- **HRV nur im Schlaffenster**, weil Tageswerte von Haltung und Belastung abhängen.
- **Ganzzahlige Rechnung.** Mit n, Summe S und Quadratsumme Q über die Basis und d = n·x − S gilt „auffällig“ bei d²·(n−1) ≥ n·(n·Q − S²) und Mindestabstand |d| ≥ 3n (bpm), 10·|d| ≥ S (ms), |d| ≥ 30n (min). Ohne Wurzel und Gleitkomma entscheiden Dart und C# gleich. Der Schnitt rundet halbe Werte auf; die Differenz ist Wert minus gerundeter Schnitt.
- **Schwellen:** 1 SD nach Kiviniemi et al. 2007 und 2010; 3 bpm nach Quer et al. 2020 (Streuung je Person 3,03 bpm). 28 und 14 Tage, 10 %, 30 min und die Verknüpfung beider Werte sind konservative Gainer-Heuristiken.
- **Bremse nach der Schlafbremse.** Greift der Schlaf, nennt die Empfehlung nur ihn. Der Ausblick „Nächstes Mal“ rechnet ohne beide.
- **Swift liefert Rohwerte**, Dart rechnet Tageszuordnung und Mittel; nur die Nachtauswertung bleibt in Swift, damit sie der des Check-ins gleicht.
- **Protokoll:** nächste freie Nummer, Konstante `SyncProtocol.DailyRecoveryVersion`.
- **Kein eigener Schalter:** wie Schritte und Energie; iOS erlaubt das Abwählen je Typ.

## Risks / Trade-offs

- Die Bremse wirkt nur in eine Richtung und verschiebt Steigerungen an geschätzt 3–8 % der Tage um eine Einheit. Sie senkt nie, die Begründung steht dabei.
- Der Schnitt wandert mit: Eine dauerhafte Verschlechterung gilt nach etwa vier Wochen als üblich.
- Der Ruhepuls von heute kann morgens fehlen, weil Apple ihn erst schätzt. Dann bremst nichts; ein späterer Lauf trägt ihn nach.

## Migration Plan

Neue Tabelle ohne Datenübernahme. Ältere Apps erhalten `upgrade_required`, sobald ein Gerät Erholungswerte speichert.
