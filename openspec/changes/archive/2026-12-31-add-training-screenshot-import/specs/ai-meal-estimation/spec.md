# ai-meal-estimation Spec Delta

## MODIFIED Requirements

### Requirement: Kontobezogene Zustimmung zur KI-Auswertung

KI-Schätzung (Text, Diktat, Foto), Etiketten-Scan, Muskelvorschlag und Screenshot-Import SHALL nur mit Zustimmung des Kontos zur aktuellen Fassung `1` laufen; ältere Versionen gelten als nicht erteilt. `GET /api/v1/account/ai-consent` MUST `granted`, `version`, `grantedAt` und `currentVersion` liefern. `PUT` mit `{ "version": 1 }` MUST idempotent erteilen, andere Versionen MUST mit `422 ai_consent_version_mismatch` enden. `DELETE` MUST idempotent `204` liefern. Der Nutzer kommt aus der Sitzung.

#### Scenario: Falsche Version

- **WHEN** ein Client `PUT /api/v1/account/ai-consent` mit `{ "version": 2 }` sendet, während die aktuelle Fassung 1 ist
- **THEN** antwortet der Server mit `422` und `ai_consent_version_mismatch` und speichert nichts

#### Scenario: Zwei Nutzer

- **GIVEN** Nutzer A hat zugestimmt, Nutzer B nicht
- **WHEN** B den Stand liest oder widerruft
- **THEN** sieht B `granted: false`, und die Zustimmung von A bleibt bestehen
