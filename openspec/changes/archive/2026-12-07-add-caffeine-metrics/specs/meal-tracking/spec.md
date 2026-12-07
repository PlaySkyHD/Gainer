## ADDED Requirements

### Requirement: Koffein-Kennzahlen

Das Koffein-Sheet SHALL in den Zoomstufen Woche und Monat unter der Kurve die Gruppe „Kennzahlen“ mit dem Periodentitel zeigen: Ø Koffeinspiegel, Nächte über Toleranz, Tage nie bei 0 mg und Ø Tagessumme. Sie MUST nur geloggte Einträge bis jetzt ab 00:00 des frühesten Koffein-Tags zählen, wie `contracts/fixtures/caffeine-metrics.json` rechnen und ohne medizinische Bewertung bleiben.

#### Scenario: Rechenbeispiel
- **GIVEN** Woche mit frühestem Koffein-Tag Montag, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg, jetzt Mittwoch 12:00; Montag 300 mg um 08:00, Dienstag 100 mg um 08:00
- **WHEN** der Nutzer das Koffein-Sheet in der Zoomstufe Woche öffnet
- **THEN** zeigt die Gruppe „Kennzahlen“ Ø Koffeinspiegel ~48 mg, Nächte über Toleranz 1 von 2, Tage nie bei 0 mg 1 von 2 und Ø Tagessumme 200 mg an 2 Tagen mit Koffein

#### Scenario: Ausblenden
- **GIVEN** die sichtbare Periode liegt vollständig vor dem ersten Koffein-Tag oder in der Zukunft, oder die Zoomstufe ist Tag
- **WHEN** das Sheet die Periode zeigt
- **THEN** fehlt die Gruppe „Kennzahlen“

#### Scenario: Geplantes zählt nicht
- **GIVEN** ein Eintrag mit Koffein liegt nach jetzt
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ändert er keine Kennzahl

#### Scenario: Leere Zählungen
- **GIVEN** in der Periode ist bis jetzt noch keine Schlafenszeit erreicht und kein Tag abgeschlossen, und kein Eintrag mit Koffein liegt im Intervall
- **WHEN** das Sheet die Kennzahlen zeigt
- **THEN** fehlen die Zeilen „Nächte über Toleranz“ und „Tage nie bei 0 mg“, und „Ø Tagessumme“ zeigt „Kein Koffein“

#### Scenario: VoiceOver
- **WHEN** VoiceOver die Zeile „Ø Koffeinspiegel“ liest
- **THEN** sagt es „Durchschnittlicher Koffeinspiegel“ statt „Ø“, und die Fußnote nennt Schätzung, Zeitraum bis jetzt und keine medizinische Aussage
