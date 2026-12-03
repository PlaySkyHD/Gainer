## MODIFIED Requirements

### Requirement: Edge leitet nur API und Health weiter

Der Edge-Container SHALL `/api/v1/*` und `/health/*` unverändert an die API weiterleiten, `/.well-known/apple-app-site-association` selbst beantworten (siehe `account-access`) und unter `/accept-invitation` eine statische HTML-Hinweisseite ohne Script ausliefern, die nichts aus der URL wiedergibt. Alle anderen Pfade MUST er mit 404 beantworten. Jede Antwort MUST die Header `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer` und `Content-Security-Policy: default-src 'none'; frame-ancestors 'none'` tragen.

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
