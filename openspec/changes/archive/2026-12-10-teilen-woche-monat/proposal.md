# Proposal

## Why

#824 teilt ein Krafttraining oder einen Tag. Nutzer wollen auch eine ganze Woche oder einen Monat zeigen: was sie trainiert haben, wie sie gegessen haben und wie sich Kraft und Gewicht entwickeln (Issue #842). Die Seite soll die Ernährung in einfachen Worten erklären.

## What Changes

- `share_links.Kind` kennt zusätzlich `week` und `month`. `LocalDate` ist der Montag bzw. der Monatserste. Es gibt keine neuen Spalten. Eine Migration erweitert die Prüfbedingungen für Art, Bezug und Mahlzeiten.
- `POST /api/v1/share-links` und `create_share_link` akzeptieren `kind = week | month` mit Datum.
  - `400 share_link_invalid` kommt, wenn das Datum kein Montag bzw. kein Monatserster ist oder der Zeitraum nicht abgeschlossen ist.
  - `404 share_link_period_empty` kommt, wenn der Zeitraum keine Daten hat.
  - Notizen sind bei Woche und Monat immer aus.
- Momentaufnahme `schemaVersion: 1` mit den neuen optionalen Teilen `week` und `month`. Die Werte rechnet Core rein und testbar: `ShareWeekSnapshots`, `ShareMonthSnapshots`.
- Seite Woche:
  - Kopf mit Befunden (Bestwert, Volumen gegenüber der Vorwoche) und Kennzahlen.
  - „Die Woche Tag für Tag“ und „Makros je Tag“ mit Strich am Tagesziel.
  - „Kurz erklärt“: Kalorien, Eiweiß, Kohlenhydrate, Fett und Erfassung.
  - „Muskeln der Woche“ mit Körperkarte.
  - „Eiweißquellen“ (nur mit Schalter) und „Einheiten“ mit Energie und ihrer Herkunft aus #820.
- Seite Monat:
  - Kopf mit Befunden (stärkste Kraftsteigerung, Gewichtstempo, Regelmäßigkeit) und Kennzahlen.
  - Kalender mit Krafttraining und Cardio, Volumen je Woche und Grundübungen mit 1RM ca.
  - Gewicht (nur mit Körpergewicht) mit 7-Tage-Durchschnitt und Zielkorridor.
  - Ernährung im Schnitt.
- App:
  - „Woche als Link teilen“ am Ende der Wochenrückschau.
  - Teilen-Symbol „Monat als Link teilen“ im Kopf der Monatsansicht, nur für abgeschlossene Monate.
  - Teilen-Sheet mit Art „Woche“ bzw. „Monat“, Schaltern „Eiweißquellen“ und „Körpergewicht“ und ohne „Notizen“.
- MCP: Beschreibung und Zusammenfassung von `create_share_link` nennen Woche und Monat. Der Skill `fitness-data-principles` nennt beide Arten.
- Datenschutzerklärung: Der Abschnitt „Geteilte Seiten“ nennt Woche und Monat.

Non-Goals: Bestzeiten im Laufen (#823), Strecken und Karten (#844), Puls (#843), laufende Zeiträume.

Keine Breaking Changes: Es gibt neue Werte für `kind` und einen neuen Fehlercode, aber kein Sync-Feld und keine Erhöhung der Sync-Protokollversion. Bestehende Momentaufnahmen bleiben gültig.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `sharing`: Ansichten Woche und Monat, Erstellen für abgeschlossene Zeiträume, Inhalte und Schalter dieser Arten, Einstiege in Wochenrückschau und Monatsansicht.
- `ai-connector`: `create_share_link` mit den Arten `week` und `month`.

## Impact

- Core: `ShareLink.cs` (Arten, Prüfung, Fehlercode), `ShareSnapshot.cs` (neue Teile), neu `ShareWeekSnapshots.cs`, `ShareMonthSnapshots.cs`, Erweiterung von `IShareTrainingSource`.
- Infrastructure: `ShareTrainingSource.PeriodAsync`, `AppDbContext` (Prüfbedingungen), Migration `ShareLinksWeekMonth`.
- Api:
  - `ShareSnapshotBuilder` (Quellen für Woche und Monat), `ShareLinkService` (abgeschlossener Zeitraum).
  - Neu `SharePageWeek.cs` und `SharePageMonth.cs`, dazu `SharePage` und `SharePageSvg`.
  - `ShareLinksController`, `GainerShareTools`, Skill `fitness-data-principles`.
- Contracts: Doc-Kommentare, `contracts/openapi/Gainer.Api.json`.
- App: `share_link.dart`, `share_link_sheet.dart`, `week_review_sheet.dart`, `calendar_month_grid.dart`, `calendar_screen.dart`, `mobile_shell.dart`.
- Edge: `deploy/Caddyfile` (Datenschutz).
