## REMOVED Requirements

### Requirement: Koffeinverlauf über mehrere Tage
**Reason**: Das Einrasten auf Perioden (E10 aus #752) ersetzt #774 durch einen durchgehenden, frei wischbaren Ausschnitt.
**Migration**: Siehe „Durchgehender Koffeinverlauf“.

### Requirement: Linien und Zugänglichkeit des Koffeinverlaufs
**Reason**: Anpassen und Lade-/Fehlerzustand beziehen sich mit #774 auf den Ausschnitt statt auf eine Seite.
**Migration**: Siehe „Linien und Zugänglichkeit des durchgehenden Koffeinverlaufs“.

## ADDED Requirements

### Requirement: Durchgehender Koffeinverlauf

Die Kurve im Koffein-Sheet SHALL in Tag, Woche und Monat (Segment und Pinch) ein durchgehender Streifen sein, der mit Schwung frei wischbar ist und nicht einrastet. Der Ausschnitt MUST 24 h (bis Schlafenszeit + 1 h, wenn sie nach Mitternacht liegt), 7 × 24 h bzw. 30 × 24 h lang sein. Die Y-Achse MUST links fest stehen und sich erst nach dem Ausrollen an den Ausschnitt anpassen. Tage MUST blockweise nachgeladen werden; Zahlen und Hinweise MUST beim gewählten Tag bleiben.

#### Scenario: Wischen über Mitternacht
- **GIVEN** das Sheet ist für einen Tag mit Koffein in „Tag“ geöffnet
- **WHEN** der Nutzer den Ausschnitt auf 15:00 bis 15:00 am Folgetag wischt
- **THEN** zeigt die Kurve ohne Lücke, mit einer Y-Achse und einer Datumslinie bei 00:00 den Verlauf, bleibt dort stehen, und Tagessumme und Tageshinweis bleiben die des gewählten Tags

#### Scenario: Zurück zum gewählten Tag
- **GIVEN** der Ausschnitt zeigt in „Tag“ nicht den gewählten Tag in der Mitte bzw. in Woche/Monat den gewählten Tag nicht unter den gezählten Tagen
- **WHEN** der Nutzer „Zu …“ antippt
- **THEN** zeigt die Kurve 00:00–24:00 des gewählten Tags bzw. dessen Mittag in der Mitte, bei reduzierter Bewegung ohne Animation

#### Scenario: Skala nach dem Ausrollen
- **GIVEN** der Nutzer wischt in einen Ausschnitt mit höherem Höchstwert
- **WHEN** der Ausschnitt ausgerollt ist
- **THEN** passt sich die Y-Achse in 250 ms an den Ausschnitt an, während des Wischens bleibt sie stehen, bei reduzierter Bewegung wechselt sie ohne Übergang

### Requirement: Grenzen des Koffeinverlaufs

Der Ausschnitt SHALL links frühestens um 00:00 des frühesten Koffein-Tags (spätestens des gewählten Tags) beginnen und rechts spätestens um 24:00 des spätesten Tags mit jetzt, letztem geplantem Eintrag oder gerundetem Wert > 0 enden, mindestens am Kurvenende des gewählten Tags. Darüber hinaus MUST er zurückfedern. Ist der Verlauf kürzer als der Ausschnitt, MUST dieser rechts enden.

#### Scenario: Grenzen
- **GIVEN** der früheste Koffein-Eintrag liegt am gewählten Tag
- **WHEN** der Nutzer weiter in die Vergangenheit wischt
- **THEN** federt die Kurve zurück, und der Ausschnitt beginnt um 00:00 des gewählten Tags

#### Scenario: Kurzer Verlauf
- **GIVEN** der Verlauf reicht nur über zwei Tage
- **WHEN** der Nutzer die Woche zeigt und wischt
- **THEN** endet der Ausschnitt an der rechten Grenze und federt in beide Richtungen zurück

### Requirement: Titel und gezählte Tage des Koffeinverlaufs

Der Titel SHALL in „Tag“ den Tag in der Mitte des Ausschnitts nennen. In Woche und Monat MUST er die 7 bzw. 30 ganzen Kalendertage nennen, deren Mittag (12:00) im Ausschnitt liegt, und sich nach dem Ausrollen aktualisieren.

#### Scenario: Mittagsregel
- **GIVEN** die Zoomstufe ist Woche
- **WHEN** der Ausschnitt um Do., 3. Dez. 12:00 bzw. 12:01 beginnt
- **THEN** lautet der Titel „3.–9. Dez.“ bzw. „4.–10. Dez.“

### Requirement: Linien und Zugänglichkeit des durchgehenden Koffeinverlaufs

Der Verlauf SHALL ab jetzt die Hauptlinie durchgezogen und „Mit Geplantem“ gestrichelt in Sekundärfarbe zeigen, letzteres nur bei abweichenden Einträgen nach jetzt im Ausschnitt und dann mit Legende; dazu eine beschriftete Linie „Jetzt“. Werte unter 0,5 mg MUST auf der Nulllinie liegen. VoiceOver MUST den Ausschnitt um eine Länge verschieben können, und Lade- und Fehlerzustand MUST je Ausschnitt erscheinen.

#### Scenario: Geplante Einträge
- **GIVEN** heute 12:00 mit 100 mg um 08:00 und 100 mg um 16:00
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve ab 12:00 die Hauptlinie durchgezogen, „Mit Geplantem“ gestrichelt mit Sprung um 16:00 und die Legende

#### Scenario: Keine geplanten Einträge
- **GIVEN** heute ohne Einträge nach jetzt
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve weder gestrichelte Linie noch Legende

#### Scenario: VoiceOver auf anderem Ausschnitt
- **GIVEN** VoiceOver ist an und die Kurve zeigt nicht den gewählten Tag
- **WHEN** VoiceOver die Kurve erreicht
- **THEN** liest es „Koffeinverlauf“ mit Titel, Höchstwert, Endwert und Toleranz und bietet Anpassen, das den Ausschnitt um eine Länge verschiebt; an einer Grenze fehlt die jeweilige Richtung

#### Scenario: Lesefehler
- **GIVEN** ein Block im Ausschnitt lässt sich nicht lesen
- **WHEN** der Ausschnitt angezeigt wird
- **THEN** steht dort „Koffeinverlauf konnte nicht geladen werden.“ mit „Erneut versuchen“, das genau diese Blöcke erneut lädt

## MODIFIED Requirements

### Requirement: Koffein-Kennzahlen

Das Koffein-Sheet SHALL in Woche und Monat unter der Kurve die Gruppe „Kennzahlen“ mit dem Titel der gezählten Tage zeigen: Ø Koffeinspiegel, Nächte über Toleranz, Tage nie bei 0 mg und Ø Tagessumme über die 7 bzw. 30 Tage, deren Mittag im Ausschnitt liegt, aktualisiert nach dem Ausrollen. Sie MUST nur geloggte Einträge bis jetzt ab 00:00 des frühesten Koffein-Tags zählen, wie `contracts/fixtures/caffeine-metrics.json` rechnen und ohne medizinische Bewertung bleiben.

#### Scenario: Rechenbeispiel
- **GIVEN** frühester Koffein-Tag Montag, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg, jetzt Mittwoch 12:00; Montag 300 mg um 08:00, Dienstag 100 mg um 08:00; gewählt ist Mittwoch
- **WHEN** der Nutzer das Koffein-Sheet in der Zoomstufe Woche öffnet und die gezählten Tage Montag bis Mittwoch enthalten
- **THEN** zeigt die Gruppe „Kennzahlen“ Ø Koffeinspiegel ~48 mg, Nächte über Toleranz 1 von 2, Tage nie bei 0 mg 1 von 2 und Ø Tagessumme 200 mg an 2 Tagen mit Koffein

#### Scenario: Ausblenden
- **GIVEN** die gezählten Tage liegen vollständig vor dem ersten Koffein-Tag oder in der Zukunft, oder die Zoomstufe ist Tag
- **WHEN** das Sheet den Ausschnitt zeigt
- **THEN** fehlt die Gruppe „Kennzahlen“

#### Scenario: Geplantes zählt nicht
- **GIVEN** ein Eintrag mit Koffein liegt nach jetzt
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ändert er keine Kennzahl

#### Scenario: Leere Zählungen
- **GIVEN** in den gezählten Tagen ist bis jetzt noch keine Schlafenszeit erreicht und kein Tag abgeschlossen, und kein Eintrag mit Koffein liegt im Intervall
- **WHEN** das Sheet die Kennzahlen zeigt
- **THEN** fehlen die Zeilen „Nächte über Toleranz“ und „Tage nie bei 0 mg“, und „Ø Tagessumme“ zeigt „Kein Koffein“

#### Scenario: VoiceOver
- **WHEN** VoiceOver die Zeile „Ø Koffeinspiegel“ liest
- **THEN** sagt es „Durchschnittlicher Koffeinspiegel“ statt „Ø“, und die Fußnote nennt Schätzung, Zeitraum bis jetzt und keine medizinische Aussage
