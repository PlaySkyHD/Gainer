# Tasks

## 1. Edge

- [x] 1.1 `deploy/Caddyfile`: `handle /datenschutz` mit Inline-HTML (Inhalt laut Design/Issue, Stand-Datum), `text/html; charset=utf-8`, Betreiberangaben aus `{$GAINER_PRIVACY_*:[nicht konfiguriert]}`; lokal mit `caddy validate`/Container-Smoke prüfen
- [x] 1.2 `deploy/compose.yaml` reicht die drei Variablen an `edge` durch; `deploy/.env.example` dokumentiert sie leer mit Zeichenhinweis
- [x] 1.3 `.github/workflows/ci.yml` Edge-Smoke: `/datenschutz` mit Defaults (Status, Content-Type, CSP, kein `<script`, „OpenAI“, `[nicht konfiguriert]`) und zweiter Container mit gesetzten Testwerten; Beleg über den CI-Job „Smoke-test the API edge proxy“

## 2. App

- [x] 2.1 `MobileAppConfiguration.privacyPolicyUri` aus dem kanonischen API-Ursprung; Unit-Test
- [x] 2.2 Pigeon-Methode `openExternalUrl(String url)`, Code neu generieren; Port `ExternalUrlPlatform` und `PigeonExternalUrlPlatform` mit Test; `MobileAuthController` nimmt den Port optional entgegen
- [x] 2.3 iOS: `openExternalUrl` mit `https`-Prüfung (`allowedExternalUrl`) und `SFSafariViewController`; XCTest für die Prüfung, Beleg über den macOS-CI-Job
- [x] 2.4 „Mehr“: Gruppe „Rechtliches“ mit Zeile „Datenschutz“; Fehlerhinweis bei Fehlschlag; Widget-Test mit Fake-Plattform für Aufruf, URL und Fehlerfall
- [x] 2.5 Betroffene Goldens über `goldens.yml` aktualisieren (Lauf 47343193391: keine neuen oder geänderten Goldens)

## 3. Abschluss

- [x] 3.1 `dart format`, `flutter analyze` und betroffene Testordner grün; `openspec validate privacy-policy-page --strict`
