# Design

Die fachlichen Entscheidungen kommen aus Issue #843 (Abschnitte „Entscheidungen“ und „Design“) und aus der vom Nutzer am 2026-12-10 bestätigten App-Ansicht 12 aus #824 (Schalter „Puls“). Alles Übrige gilt unverändert aus #824 und #842: Token, Seite, Header, Logs, Grenzen, Verwaltung und MCP-Bestätigung. Dieses Dokument hält die technischen Entscheidungen der Umsetzung fest.

## Kontext

- `ShareSnapshotBuilder` ist der einzige Schreiber von Momentaufnahmen. Den Trainingsteil baut `ShareWorkoutSnapshots.Build` (Core, rein) aus den Daten von `IShareTrainingSource`; der Tag nutzt für jedes Training dieselbe Funktion.
- Pulswerte rechnet ausschließlich `WorkoutHeartRate.Analyze` (#804): Ø/Max-Puls über die Reihe, je Satz Start, Spitze, Anstieg, Erholung nach 60 s und Hinweis `ShortRest`/`NoData`, je Übung die Mittelwerte. `get_workout_summary` liefert dieselben Werte.
- Die Energie eines Trainings speichert #820 am Training (`EnergyKcal`, `EnergyMethod`); `get_workout_summary` gibt sie unverändert aus. Die Seite liest sie, sie schätzt nicht neu.
- Die Herkunftstexte der Energie stehen schon für die Wochenseite in `SharePagePeriod.EnergyMethod`, gleichlautend mit `unit_energy_text.dart` der App.

## Entscheidungen

### Schalter „Puls“ und gespeicherter Wert

- `ShareLinkInclude` bekommt `HeartRate` (Standard `false` im Record, damit kein Aufrufer Puls unbeabsichtigt teilt).
- `ShareLinkRules.Validate` setzt `HeartRate` für Woche und Monat auf `false`, wie Notizen. Prüfbedingung `CK_share_links_heart_rate`: `"Kind" IN ('Workout', 'Day') OR NOT "IncludeHeartRate"`. #844 erweitert sie für Cardio.
- Der Builder setzt den wirksamen Wert: an nur, wenn der Schalter an ist und mindestens ein geteiltes Training eine Pulsreihe mit Signal hat (`WorkoutHeartRate.Analyze(...).AverageBpm` nicht null). Diesen Wert tragen Momentaufnahme, `ShareLinkPreview.Request` und die Spalte `IncludeHeartRate`. So zeigen Liste, Export und `list_share_links` „Puls“ genau dann, wenn die Seite ihn zeigt.
- Migration `ShareLinksHeartRate`: Spalte `IncludeHeartRate boolean NOT NULL DEFAULT false`. Bestehende Links haben keinen Puls in der Momentaufnahme, `false` stimmt für sie.
- REST: `CreateShareLinkRequest.IncludeHeartRate` ist `bool` mit Standard `false`. Grund: Puls ist ein Gesundheitsdatum, die Einwilligung gilt je Link für das, was das Sheet zeigt. Ältere Apps zeigen den Schalter nicht und senden das Feld nicht, ihr Nutzer hat Puls also nicht gewählt. Die neue App sendet das Feld immer. In `ShareLinkResponse` und `ShareLinkExportResponse` ist `IncludeHeartRate` optional (nicht `required`), wie neue Antwortfelder nach den Backend-Regeln.
- MCP: `create_share_link` bekommt den flachen Parameter `includeHeartRate` (Standard `true`), wie die übrigen Schalter; `ShareLinkIncludeResult` bekommt `HeartRate` (`include.heartRate`). Der Bestätigungsschlüssel enthält den wirksamen Wert.
- Feste Inhalte: Training und Tag nennen „Energie“ nach „Vergleich“ (feste Zeile im Sheet, Fuß der Seite, Zusammenfassung, Liste), weil die Seite die gespeicherte Energie ohne Schalter zeigt. Hat ein Training keine Energie, fehlt nur die Kachel; die Liste der festen Inhalte bleibt gleich, wie bei „Vergleich“ ohne früheres Training.
- Zusammenfassung vor der Bestätigung (nur für den Nutzer): Ist Puls wirksam an, steht „Puls“ unter „Enthalten“. Ist der Schalter aus, steht „Puls“ bei Training und Tag unter „Ausgeblendet“. Ist er an, aber ohne Pulsdaten, entfällt „Puls“.
- Fuß der Seite: „Puls“ steht unter „Enthalten“, wenn die Seite Puls zeigt. Unter „Ausgeblendet“ steht „Puls“ nie. Grund: Der Schalter erscheint nur mit Pulsdaten; „Ausgeblendet: Puls“ verriete Besuchern, dass der Nutzer einen Pulsmesser trug. Ausgeschaltet sieht die Seite damit aus wie ohne Pulsdaten. Verworfen: ein zusätzliches Merkmal „Puls vorhanden, aber ausgeblendet“ in der Momentaufnahme.

### Momentaufnahme

Alle neuen Felder sind optional; `schemaVersion` bleibt 1. Fehlen sie in alten Momentaufnahmen, zeigt die Seite die Abschnitte nicht.

- `SharedWorkout.Energy` (`Kcal`, `Method`): aus `EnergyKcal`/`EnergyMethod` des Trainings, null ohne Energie. Unabhängig vom Körpergewicht-Schalter (Entscheidung „Energie und Körpergewicht“ des Issues). Bei Methode `met` lässt sich das Gewicht aus Energie und Dauer ungefähr zurückrechnen (ohne Profilangaben etwa auf 1 kg, Review-Runde 1). Die Energie bleibt wie entschieden sichtbar; die Datenschutzerklärung nennt den Rückschluss, wie es die Wochenseite aus #842 mit Dauer und Energie je Einheit schon nahelegt.
- `SharedExercise.SetSpacingSeconds`: Arbeitssätze (kein Aufwärmsatz, erfasst wie bei `WorkingSets`) mit `CompletedAtUtc`, nach Zeit sortiert. Mittel der Abstände aufeinanderfolgender Zeitpunkte = (letzter − erster) / (Anzahl − 1), auf ganze Sekunden gerundet (half away from zero). Null bei weniger als zwei Zeitpunkten. Unabhängig vom Puls-Schalter: Satzzeiten sind kein Gesundheitsdatum. Der Abstand enthält die Satzdauer, darum heißt er „Satzabstand“ und nicht „Pause“.
- Nur mit wirksamem Puls:
  - `SharedWorkout.HeartRate`: `AverageBpm`, `MaximumBpm`, `SensorName`, `SampleIntervalSeconds` und `Curve` (`IntervalSeconds`, `Bpm`). Die Kurve ist die Reihe ab Trainingsstart bis zum Ende, für die Grafik auf höchstens 720 Punkte verdichtet: je k = ⌈n / 720⌉ Werte der größte Wert über 0, sonst 0. Der größte Wert erhält die Spitzen der Sätze. Das ist Darstellung, keine Kennzahl; Zahlen auf der Seite kommen aus `Analyze`.
  - `SharedWorkout.HeartRate.Peak` (`Exercise`, `Set`: Indizes): der Arbeitssatz mit dem höchsten `PeakBpm`, bei Gleichstand der erste in Trainingsreihenfolge. Null ohne Spitzenwert.
  - `SharedSet.HeartRate` für Arbeitssätze mit `CompletedAtUtc`: `CompletedSecond` (Sekunden ab Trainingsstart), `StartBpm`, `PeakBpm`, `RiseBpm`, `Recovery60Bpm`, `ShortRest`, `Window` mit den Rohwerten der Reihe von `CompletedAtUtc − 40 s` bis `CompletedAtUtc + 90 s` (jedes Intervall, das das Fenster berührt) und `WindowOffsetSeconds` des ersten Werts relativ zum Abhaken (z. B. −40, bei Abhaken zwischen zwei Werten −42). Aufwärmsätze bekommen keine Pulswerte.
  - `SharedExercise.HeartRate`: `AveragePeakBpm` und `AverageRecovery60Bpm` aus `WorkoutExerciseHeartRate`, nur mit mindestens einem Wert. Das sind die Mittelwerte von `get_workout_summary`: über alle Sätze der Übung mit dem Wert, „zu kurze Pause“-Sätze haben keine Erholung und zählen dort nicht. Das Issue schreibt „der Arbeitssätze“; maßgeblich sind die Vorgaben „nur Server-Funktionen“ und „Zahlen wie `get_workout_summary`“. Aufwärmsätze haben nur dann einen Wert, wenn der Nutzer sie im laufenden Training abgehakt hat (#804).
- Größe: Kurve höchstens 720 Werte, je Arbeitssatz bei 5-s-Werten 27 Werte. Ein Training mit 40 Arbeitssätzen bleibt unter 16 KB zusätzlich (Kurve etwa 3 KB, je Satz etwa 270 Byte).

### Seite

- Kennzahlen (`SharePageWorkout.Stats`, damit auch je Training des Tages):
  - „Energie“: Wert „≈ 295 kcal“ bei Schätzungen (`UnitEnergyMethods.IsEstimate`), sonst „412 kcal“; Beschriftung „Energie, “ plus Herkunft aus `SharePagePeriod.EnergyMethod`, z. B. „Energie, aus Dauer und Gewicht geschätzt“ oder „Energie, Apple Watch“. Der Wortlaut folgt der App (`unit_energy_text.dart`) und der Wochenseite; das Issue nennt „geschätzt aus Dauer und Gewicht“ sinngemäß. Ohne Energie entfällt die Kachel.
  - „Puls Ø“: „118 bpm“ mit „Puls Ø, max. 164 bpm“.
- Übungskarten: unter der Tabelle „Satzabstand Ø 2:15“. Mit Puls hat die Tabelle die Spalte „Puls“: je Arbeitssatz eine Mini-Kurve (SVG 72 × 24, `role="img"`) und der Text wie in der App („98→148 · +50 · −33“ bzw. „… · zu kurze Pause“). Aufwärmsätze zeigen „–“.
- Abschnitte nach der Muskelübersicht und vor den Übungskarten, nur mit Puls (neue Datei `SharePageHeartRate.cs`). Grund: Die Kurve ist ein Überblick über das ganze Training wie die Muskelübersicht; nach langen Übungslisten stünde sie weit unten. Die Pulswerte je Satz stehen in den Übungskarten. Auf schmalen Bildschirmen brechen die Werte der Zeilen unter den Namen um.
  - „Puls über das ganze Training“: Linie der Kurve (Lücken bei 0), Arbeitssätze als Flächen von `CompletedSecond − 30` bis `CompletedSecond`, der Bestwert-Satz (`SharedSet.Record`) kräftiger, Minutenachse. Darunter „Gemessen mit <Quelle> · 5-s-Werte“ wie in der App und die Erklärung der Flächen. `aria-label` mit Ø, Max und Dauer.
  - „Satz n in <Übung> trieb den Puls am höchsten: a → b bpm“ (Startpuls → Spitze dieses Satzes; ohne Startpuls nur „b bpm“): die Arbeitssätze dieser Übung übereinandergelegt, jeweils ab 30 s vor dem Abhaken bis 90 s danach, der genannte Satz kräftiger. Darunter je Satz „Satz 1: Start 98 bpm, Spitze 142 bpm“ und der Hinweis „Gainer kennt nur den Zeitpunkt des Abhakens, nicht den Satzbeginn. Die Kurven beginnen 30 s davor; dort liegt das Spitzenfenster aus der Satzauswertung.“ Der Hinweis fehlt im Text des Issues; er gibt die dort belegte Begründung wieder.
  - „Erholung je Übung“: je Übung mit Werten „Spitze Ø 142 bpm · Abfall nach 60 s Ø 31 bpm“ und der Hinweis „Sätze, nach denen der nächste vor 60 s abgehakt wurde, zählen beim Abfall nicht.“
- Farben und Linien über neue CSS-Klassen in `SharePage.Style`; die CSP-Hashes passen sich an, weil sie aus `Style` berechnet werden. Kein Skript.

### App

- `ShareLinkContents.heartRate` (Standard `true`, wie der Schalter) und `describe` mit „Puls“ für Training und Tag; `ShareLinkKind.hasHeartRate` gilt für Training und Tag.
- `ShareLinkFeature.heartRateAvailable(ShareLinkTarget)`: optional, ohne Wert `false`. Die Shell beantwortet ihn mit `shareLinkHeartRateAvailable` (Domäne, rein) aus dem lokalen Trainingsstand: beim Training die Pulsreihe dieses beendeten Trainings, beim Tag die beendeten, nicht gelöschten Trainings, die an diesem lokalen Tag begonnen haben (`TrainingLogRepository.readWorkoutsStartedOn`). Maßstab ist `WorkoutHeartRate.hasSignal`. Ein Fehler beim Lesen lässt den Schalter verborgen.
- Das Sheet fragt beim Öffnen und zeigt „Puls“ als letzten Schalter im Abschnitt „Inhalte“, nur mit Ergebnis `true`. Gesendet wird `includeHeartRate = verfügbar && Schalter`. Woche und Monat haben keinen Schalter und senden `false`.
- Der Vertrag liest `includeHeartRate` in der Liste tolerant (fehlend = `false`), damit eine neue App mit einem älteren Server funktioniert.

### Datenschutz und MCP-Skills

- `deploy/Caddyfile`, „Geteilte Seiten“: beim Training und beim Tag Energie mit Herkunft und Satzabstand; Puls über das Training und je Satz samt Namen des Pulssensors (bei Gurten der Bluetooth-Name) nur, wenn das Training Pulsdaten hat und der Nutzer „Puls“ eingeschaltet lässt; dazu der mögliche Rückschluss von einer geschätzten Energie auf das Körpergewicht. Die CI prüft beide Sätze im Smoke-Test von `/datenschutz`. Die Rechtsgrundlage (Einwilligung je Link, Art. 9) gilt schon. Privacy Manifeste unverändert: Die App erhebt keine neuen Daten, die Seite entsteht auf dem Server.
- MCP-Skills: `fitness-data-principles` nennt in der Tabelle die Schalter mit ihrem Standard („only when switched on“ für Körpergewicht, Notizen, Mahlzeiten). Puls ist standardmäßig an; die Tool-Beschreibung nennt den Schalter. Die Tabelle bleibt wie im Issue entschieden unverändert. Die übrigen Skills und `GainerMcpGuidance` sprechen nicht über Inhalte geteilter Seiten.
- Satzabstand: nur auf der geteilten Seite, kein neues Feld in `get_workout_summary`. Die Parität gilt von der App zum MCP-Server, die App zeigt den Wert nicht, `get_workout` liefert die Abhakzeiten, und das Issue begrenzt MCP auf `includeHeartRate`.

## Risiken

- Lange Trainings: Die Verdichtung begrenzt die Kurve; die Fenster wachsen nur mit der Zahl der Arbeitssätze.
- Uhrzeiten: `CompletedSecond` ist relativ zum Start; die Seite rechnet keine Zeitzonen um.
- Parallel ändert #837 Migrationen und MCP-Registrierung; die Migration wird vor dem Merge auf dem neuesten main neu erzeugt.
