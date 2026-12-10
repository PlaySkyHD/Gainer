# Tasks

## 1. Schalter und Datenmodell

- [x] 1.1 `ShareLinkInclude.HeartRate`, `Validate` setzt ihn bei Woche und Monat auf `false`; Spalte und Prüfbedingung `CK_share_links_heart_rate` in `AppDbContext`, `ShareLinkStore`, `AccountDataExportQuery`, Migration `ShareLinksHeartRate`.

  Prüfung: `SharePeriodSnapshotsTests` (Regeln), `ShareLinkStoreTests` (Speichern, Liste, Prüfbedingung), `ModelSnapshotTests`, `PendingMigrationCheckTests`, `PersistenceModelTests`.

## 2. Momentaufnahme

- [x] 2.1 Eingaben: `ShareWorkoutInput` mit Pulsreihe und Energie, `ShareSetInput` mit `CompletedAtUtc`; `ShareTrainingSource` lädt sie.

  Prüfung: `ShareSnapshotTests` (Postgres, zwei Nutzer, Training mit Pulsreihe und Satzzeiten).
- [x] 2.2 `ShareWorkoutSnapshots.Build`: Energie, Satzabstand, mit Puls Ø/Max, Quelle, verdichtete Kurve, Höchster Satz, je Arbeitssatz Werte und Fenster, je Übung Mittelwerte aus `WorkoutHeartRate.Analyze`.

  Prüfung: `ShareWorkoutHeartRatesTests` (Satzabstand 2:18 mit Rundung, ein Zeitpunkt, Aufwärmsatz zählt nicht; Puls aus: kein Feld; Fenster −40/+90 s; Verdichtung über 720 Werte; höchster Satz; Energie bei ausgeblendetem Körpergewicht).
- [x] 2.3 `ShareSnapshotBuilder` setzt den wirksamen Schalter für Training und Tag, `ShareLinkPreview` trägt ihn.

  Prüfung: `ShareSnapshotTests` (Training ohne Pulsdaten speichert aus; Tag mit Training mit Puls; Zahlen gleich `get_workout_summary`; Puls aus: kein `heartRate` und kein bpm-Wert im JSON).

## 3. Seite

- [x] 3.1 Kacheln „Energie“ und „Puls Ø“, „Satzabstand Ø“ und Spalte „Puls“ mit Mini-Kurven in `SharePageWorkout`; neue Abschnitte in `SharePageHeartRate`; CSS; Fuß mit „Energie“ und „Puls“.

  Prüfung: `SharePageTests` (Kacheln mit „≈“, Herkunft, ohne Energie keine Kachel; Abschnitte und Texte; Tag mit denselben Inhalten; ausgeschaltet ohne Pulsabschnitt und ohne „Puls“ im Fuß; CSP-Hash).

## 4. REST und MCP

- [x] 4.1 `CreateShareLinkRequest`, `ShareLinkResponse`, `ShareLinkExportResponse` mit `IncludeHeartRate`, `ShareLinksController`, `AccountExportController`, OpenAPI.

  Prüfung: `ShareLinksApiTests` (mit und ohne Feld, Liste), Exporttest in `ShareLinkAccountTests`.
- [x] 4.2 `create_share_link` mit `includeHeartRate`, Zusammenfassung mit „Puls“, `list_share_links` mit `include.heartRate`.

  Prüfung: `ConnectorFlowTests.ShareLinks` (Puls an und aus, zwei Nutzer).

## 5. App

- [x] 5.1 `ShareLinkContents.heartRate`, Vertrag `includeHeartRate`, `ShareLinkFeature.heartRateAvailable`, `TrainingLogRepository.readWorkoutsStartedOn`, Verdrahtung in `mobile_shell.dart`.

  Prüfung: `share_link_repository_test.dart` (Feld gesendet und gelesen, fehlend = aus) und `test/domain/sharing/share_link_heart_rate_test.dart` (Training mit und ohne Reihe, Tag mit beendetem Training mit Puls, laufendes Training zählt nicht).
- [x] 5.2 Schalter „Puls“ im Teilen-Sheet nur mit Pulsdaten, Standard an; gesendet nur, wenn sichtbar und an.

  Prüfung: `share_link_sheet_test.dart` (Training mit und ohne Pulsdaten, Tag, Ausschalten, Textgröße 2,0) und ein Golden des Sheets mit „Puls“.

## 6. Datenschutz und Abschluss

- [x] 6.1 `deploy/Caddyfile`: „Geteilte Seiten“ nennt Energie, Satzabstand, Puls mit Sensorname und Schalter sowie den Rückschluss von geschätzter Energie auf das Körpergewicht.

  Prüfung: `caddy validate` (Image `caddy:2.11.9-alpine`); CI-Job „Container images“, Schritt „Smoke-test the API edge proxy“ (`/datenschutz`) mit `grep -q` auf den Puls-Satz samt Sensorname und den Rückschluss auf das Körpergewicht.
- [x] 6.2 Community-Dateien: `README.md` (Teilen), `ACCESSIBILITY.md` (Pulsgrafiken mit Beschreibung und Text) und `SECURITY.md` (Puls nur mit Schalter) nennen den Puls auf geteilten Seiten.

  Prüfung: Abgleich mit `SharePageHeartRate` (`role="img"`, `aria-label`) und `SharePageTests.HeartRate`.
- [x] 6.3 Abschlussprüfungen: `graphify update .`; `dotnet format`, `flutter analyze`, `dart format`, Komplexitätscheck; die betroffenen Testklassen und -ordner; `openspec validate teilen-puls-energie --strict`.
