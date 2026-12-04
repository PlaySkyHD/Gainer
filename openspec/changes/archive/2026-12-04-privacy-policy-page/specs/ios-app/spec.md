## MODIFIED Requirements

### Requirement: Edge leitet nur API und Health weiter

Der Edge-Container SHALL `/api/v1/*` und `/health/*` an die API weiterleiten, `/.well-known/apple-app-site-association` selbst beantworten (siehe `account-access`) und unter `/accept-invitation` und `/datenschutz` statische Seiten ohne Script liefern. Alle anderen Pfade MUST er mit 404 beantworten. Jede Antwort MUST `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer` und `Content-Security-Policy: default-src 'none'; frame-ancestors 'none'` tragen.

#### Scenario: Startseite
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Client `GET /` aufruft
- **THEN** antwortet der Edge mit 404 und der CSP `default-src 'none'; frame-ancestors 'none'`

#### Scenario: API-Aufruf
- **GIVEN** Edge und API laufen
- **WHEN** die iOS-App `GET /api/v1/auth/session` aufruft
- **THEN** leitet der Edge den Request an die API weiter und gibt deren Antwort zurück

#### Scenario: Health-Prüfung
- **GIVEN** Edge und API laufen
- **WHEN** der Betreiber `GET /health/ready` über den Edge aufruft
- **THEN** liefert der Edge die Antwort der API

#### Scenario: Einladungsseite ohne App
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /accept-invitation?token=geheim` aufruft
- **THEN** antwortet der Edge mit 200, `text/html` und der CSP `default-src 'none'; frame-ancestors 'none'`, die Seite nennt die Gainer-App und enthält `geheim` nicht

## ADDED Requirements

### Requirement: Datenschutzerklärung am Edge

Der Edge SHALL unter `/datenschutz` eine deutsche Datenschutzerklärung als `text/html; charset=utf-8` ohne Script liefern. Verantwortlicher, Kontakt-Mail und Hosting MUST er aus `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL` und `GAINER_PRIVACY_HOSTING` einsetzen, ungesetzt als `[nicht konfiguriert]`; das Repository MUST keine dieser Angaben enthalten. Jede Aussage der Seite MUST dem Code entsprechen.

#### Scenario: Seite ohne Betreiberangaben
- **GIVEN** der Edge-Container läuft ohne die drei Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** antwortet der Edge mit 200, `text/html; charset=utf-8` und der CSP `default-src 'none'; frame-ancestors 'none'`
- **AND** die Seite nennt OpenAI, enthält kein `<script` und zeigt `[nicht konfiguriert]` für Verantwortlichen, Kontakt und Hosting

#### Scenario: Seite mit Betreiberangaben
- **GIVEN** der Edge-Container läuft mit gesetzten Werten für die drei Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite genau diese Werte statt `[nicht konfiguriert]`

### Requirement: Datenschutz unter Mehr

Die App SHALL unter „Mehr“ in der Gruppe „Rechtliches“ die Zeile „Datenschutz“ zeigen. Ein Tipp MUST `MobileAppConfiguration.privacyPolicyUri` (`<kanonischer API-Ursprung>/datenschutz`) über die Pigeon-Methode `openExternalUrl` in einem Safari-View-Controller öffnen. Die native Seite MUST andere Schemata als `https` ablehnen; ein Fehler MUST als Fehlerhinweis erscheinen, ohne Absturz.

#### Scenario: Datenschutz öffnen
- **GIVEN** die App ist mit dem API-Ursprung `https://api.gainer.example` konfiguriert
- **WHEN** der Nutzer unter „Mehr“ auf „Datenschutz“ tippt
- **THEN** öffnet die App `https://api.gainer.example/datenschutz`

#### Scenario: Öffnen schlägt fehl
- **GIVEN** die native Seite lehnt die URL ab oder kann sie nicht zeigen
- **WHEN** der Nutzer auf „Datenschutz“ tippt
- **THEN** zeigt die App einen Fehlerhinweis und bleibt bedienbar

#### Scenario: Kein https
- **WHEN** `openExternalUrl` eine URL mit dem Schema `http` erhält
- **THEN** lehnt die native Seite sie ab und öffnet nichts
