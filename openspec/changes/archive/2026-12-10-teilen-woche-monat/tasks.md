# Tasks

## 1. Arten und Prüfung

- [x] 1.1 `ShareLinkKind.Week`/`Month`, Drahtnamen, `Validate`:
  - Montag bzw. Monatserster;
  - Notizen aus;
  - Code `share_link_period_empty`.

  Prüfung: `SharePeriodSnapshotsTests.RulesAcceptOnlyMondaysAndFirstDaysAndTurnNotesOffForPeriods`.
- [x] 1.2 Prüfbedingungen in `AppDbContext`, Migration `ShareLinksWeekMonth`.

  Prüfung: `ModelSnapshotTests`, `PendingMigrationCheckTests`, `PersistenceModelTests`, `ShareLinkStoreTests` (Prüfbedingungen).

## 2. Momentaufnahme

- [x] 2.1 `SharedWeek`/`SharedMonth` in `ShareSnapshot`, `ShareWeekSnapshots.Build` mit den Regeln zu Kalorienstatus, „Kurz erklärt“, Eiweißquellen, Muskeln, Einheiten und Schaltern.

  Prüfung: `SharePeriodSnapshotsTests` (Fixture-Woche: Zahlen, Tage ohne Eintrag, ±5 %, ohne Eiweißquellen, ohne Körpergewicht).
- [x] 2.2 `ShareMonthSnapshots.Build` mit Kalenderstufen, Volumen je Woche, Grundübungen, 7-Tage-Linie, Zielkorridor, Gewichtstempo, Regelmäßigkeit und Ernährung im Schnitt.

  Prüfung: `SharePeriodSnapshotsTests` (Fixture-Monat, ohne Körpergewicht, eine Einheit je Übung).
- [x] 2.3 `IShareTrainingSource.PeriodAsync` (Infrastruktur), dazu Wochen- und Monatsteil im `ShareSnapshotBuilder` mit abgeschlossenem Zeitraum und leerem Zeitraum.

  Prüfung: `ShareSnapshotTests` (Postgres, zwei Nutzer, Überschriften, ausgeblendete Werte fehlen im JSON) und `ShareLinksApiTests` (laufende Woche 400, leerer und fremder Monat 404).

## 3. Seite

- [x] 3.1 `SharePageWeek` und `SharePageMonth` mit SVG (Tagesbalken, Kalender, Wochenbalken, Gewichtslinie), Meta-Angaben und Fuß.

  Prüfung: `SharePageTests` (Überschriften, Abschnitte, „Kurz erklärt“, Energie mit Herkunft, ausgeblendete Inhalte, CSP-Hashes). `Gainer.Api` gibt dafür wie `Gainer.Infrastructure` seine internen Typen an `Gainer.IntegrationTests` frei.

## 4. REST und MCP

- [x] 4.1 `ShareLinksController` (Arten, Fehlercode 404), Verträge, OpenAPI.

  Prüfung: `ShareLinksApiTests` (Woche 201, laufende Woche 400, leerer Monat 404); `contracts/openapi/Gainer.Api.json` bleibt unverändert, weil sich nur Doku-Kommentare ändern.
- [x] 4.2 `create_share_link` mit `week`/`month`, Zusammenfassung, Fehlertext; Skill `fitness-data-principles`.

  Prüfung: `ConnectorFlowTests.ShareLinks` (beide Arten mit Bestätigung, zwei Nutzer) und `ConnectorFlowTests` (Skill-Tool-Namen).

## 5. App

- [x] 5.1 `ShareLinkKind.week`/`month`, Ziele, Inhalte, Fehler `emptyPeriod`, Sheet-Varianten ohne Notizen mit „Eiweißquellen“.

  Prüfung: `share_link_period_sheet_test.dart`, `share_link_repository_test.dart` und die Goldens `share_link_sheet_week`/`share_link_sheet_month`.
- [x] 5.2 „Woche als Link teilen“ in der Wochenrückschau, Teilen-Symbol im Monatskopf (nur vergangene Monate), Verdrahtung in `mobile_shell.dart`.

  Prüfung: `share_link_period_entry_test.dart` (Wochenrückschau aus Kalender und Statistik, Woche nur mit Wasser ohne Taste, Monatskopf, jeweils mit und ohne Teilen-Funktion), `calendar_month_share_real_font_test.dart` (Monatsname bleibt mit echter Schrift ganz) sowie die unveränderten Goldens von Kalender und Wochenrückschau.

## 6. Datenschutz und Abschluss

- [x] 6.1 `deploy/Caddyfile`: „Geteilte Seiten“ nennt Woche und Monat.

  Prüfung: `caddy validate` (Image `caddy:2.11.9-alpine`); einen Test der Datenschutzseite gibt es nicht.
- [x] 6.2 Abschlussprüfungen:
  - `graphify update .`;
  - `dotnet format`, `flutter analyze`, `dart format` und der Komplexitätscheck;
  - die betroffenen Testordner;
  - `openspec validate teilen-woche-monat --strict`.
