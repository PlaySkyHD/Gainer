# Design

## D1 Muskeln einer Übung

Gezählt werden nur bekannte Muskelschlüssel ohne Wiederholungen. Steht ein Muskel in beiden Listen (ältere Daten), zählt er als Hauptmuskel. Reihenfolge: erst Haupt-, dann Hilfsmuskeln in der Reihenfolge der Übung. Wochensätze je Muskel gewichten wie die Muskelkarte: Hauptmuskel ganz, Hilfsmuskel halb.

## D2 Alternativen

Kandidaten sind alle Übungen aus Basiskatalog und eigenen Übungen außer der Übung selbst und archivierten Übungen. Ein Kandidat braucht mindestens einen Hauptmuskel der Übung als eigenen Hauptmuskel; sonst trainiert er einen anderen Hauptbeweger und ist kein Ersatz.

| Überschneidung | Punkte |
| --- | --- |
| Hauptmuskel in beiden (`sharedPrimaryMuscles`) | 4 |
| Hauptmuskel der einen, Hilfsmuskel der anderen | 2 |
| Hilfsmuskel in beiden | 1 |

Die beiden letzten Gruppen stehen zusammen in `sharedOtherMuscles`. `otherPrimaryMuscles` sind Hauptmuskeln des Kandidaten, die die Übung gar nicht trainiert. Reihenfolge: Punkte absteigend, dann weniger `otherPrimaryMuscles` (gezieltere Übung zuerst), dann Name (ordinal), dann ID (ordinal als Text). `sameEquipment` vergleicht die Geräte nach Trimmen ohne Groß- und Kleinschreibung und ist `null`, wenn eines fehlt; das Gerät fließt bewusst nicht in die Punkte ein, weil ein Gerätewechsel beim Reizwechsel erwünscht sein kann.

Beispiel (Fixture `bankdruecken`): Bankdrücken (Brust; Trizeps, vordere Schulter) gegen Dips (Trizeps, Brust; vordere Schulter): Brust 4 + Trizeps gekreuzt 2 + vordere Schulter 1 = 7.

Standard 5, höchstens 20 Alternativen über MCP; „Reiz wechseln“ nennt die ersten 3.

## D3 Übungskontext

Grundlage ist die Trainingsanalyse des Zeitraums (4 W, 3 M Standard, 1 J) mit dem ganzen Katalog. Pläne: Einträge nicht archivierter Pläne nach Reihenfolge, Name, ID; Position ab 1 und Zahl der Einträge des Plans. Letzte Einheiten: Standard 5, höchstens 20, neueste zuerst. Anteil je Muskel der Übung: gewichtete Arbeitssätze der Übung geteilt durch die aller Übungen im Zeitraum, × 100, auf 2 Nachkommastellen (Hälfte weg von 0), `null` ohne Sätze des Muskels; Sätze je Woche = Sätze × 7 / Tage des Zeitraums. Die Analyse im Kontext kommt ohne `SessionDetails`; die Einheiten stehen nur in `recentSessions`.

Die Übung wird über ID oder Namen gefunden, und zwar im Katalog, den die Abfrage in derselben RepeatableRead-Transaktion liest (keine begrenzte Suche). Namen werden getrimmt und ohne Groß- und Kleinschreibung verglichen, höchstens 160 Zeichen. Reihenfolge: exakter Name unter aktiven Übungen; sonst exakter Name unter archivierten, nur wenn eindeutig; sonst Teil des Namens unter aktiven Übungen. Mehrere Treffer einer Stufe ergeben einen Fehler, der bis zu 10 Treffer mit Herkunft und ID nennt, z. B. „Latzug (eigene, archiviert, ID …)“.

Katalog-Muskeln und die Satzsummen der Zeitraumhälften werden je Anfrage einmal abgeleitet (`ExerciseCatalogIndex`, `AnalysisHalves`) und an Rangfolge, Gründe und Anteile übergeben.

## D4 Gründe in der Trainingsanalyse

Nur für `Stagnating` und `Regressing`. Der Zeitraum wird bei Tage / 2 (abgerundet) geteilt; die erste Hälfte hat so viele Tage, die zweite den Rest (4 W bis Mittwoch: 24 Tage, 12 + 12).

- `MuscleVolumeDecreased` / `MuscleVolumeIncreased`: Für jeden Muskel der Übung werden die gewichteten Wochensätze aller Übungen je Hälfte verglichen. Änderung = (zweite × Tage der ersten − erste × Tage der zweiten) / (erste × Tage der zweiten) × 100. Das entspricht dem Vergleich der Sätze je Tag, vermeidet aber periodische Divisionen; das Ergebnis wird wie in der Analyse vor jedem Schwellenvergleich auf 2 Nachkommastellen gerundet. Schwelle ±20 %: kleinere Schwankungen entstehen schon durch eine ausgefallene Einheit. Ohne Sätze in der ersten Hälfte gibt es keinen Grund.
- `SharedMuscleFatigue`: jede andere Übung mit mindestens 3 Trend-Einheiten und einem Ermüdungssignal, die einen Hauptmuskel der Übung als Hauptmuskel hat.
- `OverallFatigue`: wenn die Gesamtanalyse `Fatigued` ist.

Beispiel (Fixture `ursachen-und-alternativen`): Latissimus 19 Sätze in den ersten 12 Tagen, 8 in den zweiten 12: (8 × 12 − 19 × 12) / (19 × 12) = −57,89 %, je Woche 11,08 → 4,67.

## D5 App

Der Tab „Kontext“ lädt erst beim ersten Öffnen, liest Trainings und Pläne parallel und hat einen eigenen Lade- und Fehlerzustand; ein Fehler dort lässt Verlauf, Graph und Rekorde unberührt. Der Schalter für Aufwärmsätze wirkt im Kontext nicht, steht dort deshalb nicht und lädt ihn nicht neu. Er rechnet offline wie Statistik und Analyse: Trainingsanalyse über 3 Monate (Standard des Tools), Kontext und 5 Alternativen (Standard des Tools). Ein Tipp auf eine Alternative ersetzt die Seite durch deren Kontext, damit sich keine Seiten stapeln. Das Detail der Trainingsanalyse zeigt „Mögliche Ursachen“ bei Stagnation und Rückschritt und bei „Reiz wechseln“ die Alternativen aus der Empfehlung.
