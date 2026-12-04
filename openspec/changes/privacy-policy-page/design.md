# Design

## Context

Der Edge (`deploy/Caddyfile`) beantwortet `/accept-invitation` bereits mit Inline-HTML aus einem `respond <<HTML`-Heredoc und setzt die AASA-App-ID über `{$GAINER_APPLE_APP_ID:…}` zur Parse-Zeit. Native Funktionen der App laufen laut `.agents/instructions/mobile.instructions.md` über Pigeon; Ports in `platform_ports.dart` mit schmalen Pigeon-Adaptern (Beispiel `PigeonFileSharePlatform`).

## Goals / Non-Goals

**Goals:**
- Öffentliche, statische Datenschutzseite am Edge, deren Aussagen im Code belegt sind.
- Keine personenbezogenen Betreiberangaben im Repository.
- Ein Tipp unter „Mehr“ öffnet genau diese Seite in der App.

**Non-Goals:**
- KI-Zustimmung (#634), Runbook (#636), Kontolöschung in der App, Impressum.

## Decisions

1. **Inline-HTML im Caddyfile** nach dem Muster von `/accept-invitation`, ohne Script/CSS, CSP bleibt `default-src 'none'; frame-ancestors 'none'`. Verworfen: `file_server` mit Datei im Image (zusätzliches `root`-Verzeichnis, mehr Angriffsfläche).
2. **Betreiberangaben aus Umgebungsvariablen** `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL`, `GAINER_PRIVACY_HOSTING` mit Default `[nicht konfiguriert]`. Caddy ersetzt `{$VAR:default}` beim Parsen auch im Heredoc. Caddy nimmt seinen Default nur für ungesetzte Variablen; `deploy/compose.yaml` setzt leere oder fehlende Werte deshalb selbst auf `[nicht konfiguriert]` (lokal belegt: leer gesetzte Variable ergab eine leere Stelle). Die Werte werden nicht HTML-escaped; `.env.example` verlangt deshalb Werte ohne `<`, `>` und ohne `{`/`}` (Caddy-Platzhalter). Die Werte stammen ausschließlich vom Betreiber.
3. **Inhalt** folgt den im Issue genannten Quellen (u. a. `AppDbContext.cs`, `GainerApiExtensions.cs`, `deploy/scripts/backup.sh`, `NativeHealthKit.swift`, `NativeHealthActivity.swift`, `NativeCapture.swift`, `MealImageSanitizer.cs`, `THIRD_PARTY_POLICY.md`, `NativeDictation.swift`, `AccountExportController`). Keine Aussage zur KI-Zustimmung.
4. **`privacyPolicyUri` in `MobileAppConfiguration`**, abgeleitet aus `ApiConfiguration.canonicalApiOrigin` + `/datenschutz`. Kein anderer Code baut die URL.
5. **Port `ExternalUrlPlatform`** mit Adapter `PigeonExternalUrlPlatform` (Muster `FileSharePlatform`). `MobileAuthController` nimmt ihn optional entgegen (Default Pigeon), damit Widget-Tests einen Fake setzen. Verworfen: `url_launcher` (native Funktionen über Pigeon).
6. **iOS**: `openExternalUrl` prüft über die reine statische Funktion `allowedExternalUrl`, dass Schema `https` und ein Host vorhanden sind, sonst `PigeonError` `invalid_url`. Danach `SFSafariViewController` modal über dem obersten View-Controller. Die Prüfung ist ohne UI per XCTest testbar.
7. **„Mehr“**: Neue Gruppe „Rechtliches“ mit Zeile „Datenschutz“ (`CupertinoIcons.lock_shield`), als letzte Gruppe vor dem Abmelden, das laut bestehendem Kommentar als eigene Gruppe am Ende steht. Schlägt das Öffnen fehl, zeigt die App eine Fehler-Bestätigung (`showGainerConfirmation`, Art `error`) „Datenschutz konnte nicht geöffnet werden.“; kein Absturz.

## Risks / Trade-offs

- [Betreiberwerte mit `<`/`>` oder Klammern brechen das HTML] → Hinweis in `.env.example`; die Werte setzt nur der Betreiber.
- [Inhalt veraltet bei späteren Funktionsänderungen] → Seite trägt ein Stand-Datum; neue Datenflüsse müssen die Seite anpassen (Spec-Anforderung).
- [Golden-Änderung der „Mehr“-Seite] → Goldens über `goldens.yml` aktualisieren.
