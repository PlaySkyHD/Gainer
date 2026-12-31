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

### Requirement: Durchsetzung der KI-Zustimmung am Server

Ohne gültige Zustimmung MUST jeder der vier KI-Endpunkte (`meal-estimates`, `label-scans`, `muscle-suggestions`, `screenshot-imports`) mit `403` und `ai_consent_required` antworten, bevor Kontingent, Bildprüfung oder Provider angefasst werden. Manuelle Eingabe, Barcode, Open-Food-Facts- und BLS-Suche MUST ohne Zustimmung unverändert funktionieren.

#### Scenario: Server ohne Zustimmung

- **GIVEN** ein Konto ohne Zustimmung oder mit einer Zustimmung zu einer älteren Version
- **WHEN** es eine Mahlzeit-Schätzung, einen Etiketten-Scan, einen Muskelvorschlag oder einen Screenshot-Import anfragt
- **THEN** antwortet der Server mit `403` und `ai_consent_required`, ruft den Provider nicht auf und verbraucht kein Kontingent

#### Scenario: Ohne Zustimmung manuell erfassen

- **GIVEN** ein Nutzer hat der KI-Auswertung nicht zugestimmt
- **WHEN** er ein Lebensmittel per Barcode, Suche oder manueller Eingabe erfasst
- **THEN** erscheint kein Zustimmungsdialog, und der Eintrag wird wie bisher gespeichert
