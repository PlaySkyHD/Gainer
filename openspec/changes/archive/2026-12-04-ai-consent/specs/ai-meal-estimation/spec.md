## MODIFIED Requirements

### Requirement: Informierte und datensparsame Fotoverarbeitung

Vor dem ersten Foto-Upload MUST eine gültige KI-Zustimmung des Kontos vorliegen (siehe „Kontobezogene Zustimmung zur KI-Auswertung“); einen Hinweis vor jedem Foto zeigt die App nicht. Das System MUST Bildmetadaten entfernen und OpenAI mit `store=false` aufrufen. Bild, Freitext und Providerantwort DÜRFEN nicht in Logs, Traces oder Metrics gelangen. Temporäre Bilddaten MUST nach Abschluss oder Fehler verworfen werden und DÜRFEN nicht in PostgreSQL oder Blob Storage verbleiben.

#### Scenario: Erster Foto-Upload

- **GIVEN** ein Nutzer hat der KI-Auswertung noch nicht zugestimmt
- **WHEN** er erstmals ein Mahlzeitenfoto analysieren lassen möchte
- **THEN** zeigt die Anwendung vor der Bildauswahl den Zustimmungsdialog und startet ohne „Zustimmen“ keinen Providerrequest

#### Scenario: Foto mit erteilter Zustimmung

- **GIVEN** der Nutzer hat der aktuellen Fassung zugestimmt
- **WHEN** er „Foto“ in der Schätzung oder den Etiketten-Scan tippt
- **THEN** öffnet die App direkt die Bildquellen-Auswahl ohne weiteren Dialog

#### Scenario: Analyse wurde beendet

- **GIVEN** ein Bild wurde für eine Schätzung temporär verarbeitet
- **WHEN** der Provider erfolgreich antwortet oder der Request fehlschlägt
- **THEN** werden die temporären Bildbytes verworfen und normale Telemetrie enthält weder Bildinhalt noch Freitext noch strukturierte Providerantwort

## ADDED Requirements

### Requirement: Kontobezogene Zustimmung zur KI-Auswertung

KI-Schätzung (Text, Diktat, Foto), Etiketten-Scan und Muskelvorschlag SHALL nur mit Zustimmung des Kontos zur aktuellen Fassung `1` laufen; ältere Versionen gelten als nicht erteilt. `GET /api/v1/account/ai-consent` MUST `granted`, `version`, `grantedAt` und `currentVersion` liefern. `PUT` mit `{ "version": 1 }` MUST idempotent erteilen, andere Versionen MUST mit `422 ai_consent_version_mismatch` enden. `DELETE` MUST idempotent `204` liefern. Der Nutzer kommt aus der Sitzung.

#### Scenario: Falsche Version

- **WHEN** ein Client `PUT /api/v1/account/ai-consent` mit `{ "version": 2 }` sendet, während die aktuelle Fassung 1 ist
- **THEN** antwortet der Server mit `422` und `ai_consent_version_mismatch` und speichert nichts

#### Scenario: Zwei Nutzer

- **GIVEN** Nutzer A hat zugestimmt, Nutzer B nicht
- **WHEN** B den Stand liest oder widerruft
- **THEN** sieht B `granted: false`, und die Zustimmung von A bleibt bestehen

### Requirement: Durchsetzung der KI-Zustimmung am Server

Ohne gültige Zustimmung MUST jeder der drei KI-Endpunkte (`meal-estimates`, `label-scans`, `muscle-suggestions`) mit `403` und `ai_consent_required` antworten, bevor Kontingent, Bildprüfung oder Provider angefasst werden. Manuelle Eingabe, Barcode, Open-Food-Facts- und BLS-Suche MUST ohne Zustimmung unverändert funktionieren.

#### Scenario: Server ohne Zustimmung

- **GIVEN** ein Konto ohne Zustimmung oder mit einer Zustimmung zu einer älteren Version
- **WHEN** es eine Mahlzeit-Schätzung, einen Etiketten-Scan oder einen Muskelvorschlag anfragt
- **THEN** antwortet der Server mit `403` und `ai_consent_required`, ruft den Provider nicht auf und verbraucht kein Kontingent

#### Scenario: Ohne Zustimmung manuell erfassen

- **GIVEN** ein Nutzer hat der KI-Auswertung nicht zugestimmt
- **WHEN** er ein Lebensmittel per Barcode, Suche oder manueller Eingabe erfasst
- **THEN** erscheint kein Zustimmungsdialog, und der Eintrag wird wie bisher gespeichert

### Requirement: Zustimmungsdialog vor KI-Aktionen

Ohne bekannte Zustimmung MUST die App vor jeder KI-Aktion den Dialog „KI-Auswertung erlauben?“ mit „Zustimmen“, „Datenschutzerklärung“ und „Abbrechen“ zeigen; er nennt OpenAI, nicht übertragene Daten, 30 Tage Aufbewahrung und den Widerruf unter „Mehr → Datenschutz“. „Abbrechen“ MUST nichts senden. „Zustimmen“ MUST speichern und fortsetzen, bei Fehler mit Hinweis abbrechen. „Datenschutzerklärung“ öffnet die Erklärung und zeigt den Dialog erneut. Den Stand hält die App nur im Speicher des Kontos.

#### Scenario: Text-Schätzung ohne Zustimmung

- **GIVEN** ein Nutzer hat der KI-Auswertung nicht zugestimmt
- **WHEN** er eine Mahlzeit beschreibt und „Schätzen“ tippt
- **THEN** zeigt die App den Dialog „KI-Auswertung erlauben?“ und sendet keine Anfrage an die Schätzung

#### Scenario: Abbrechen

- **GIVEN** der Zustimmungsdialog ist offen
- **WHEN** der Nutzer „Abbrechen“ tippt
- **THEN** endet die Aktion ohne Meldung, und weder Zustimmung noch Anfrage gehen an den Server

#### Scenario: Zustimmen

- **GIVEN** der Zustimmungsdialog vor einer Text-Schätzung ist offen
- **WHEN** der Nutzer „Zustimmen“ tippt
- **THEN** speichert der Server die Zustimmung zur Version 1, die Schätzung läuft, und weitere Schätzungen zeigen keinen Dialog

#### Scenario: Zweites Gerät

- **GIVEN** der Nutzer hat auf seinem ersten iPhone zugestimmt
- **WHEN** er auf einem zweiten iPhone mit demselben Konto den Muskelvorschlag startet
- **THEN** erscheint kein Dialog

### Requirement: Wiederholung nach fehlender Zustimmung

Antwortet der Server während einer KI-Aktion mit `ai_consent_required`, MUST die App den bekannten Stand verwerfen, den Zustimmungsdialog zeigen und die Anfrage nach „Zustimmen“ genau einmal wiederholen. Nach „Abbrechen“ MUST die Aktion ohne weitere Anfrage enden.

#### Scenario: Widerruf auf einem anderen Gerät

- **GIVEN** die App kennt die Zustimmung, der Nutzer hat sie aber auf einem anderen Gerät widerrufen
- **WHEN** er eine Schätzung startet und der Server `ai_consent_required` meldet
- **THEN** zeigt die App den Dialog und wiederholt die Schätzung nach „Zustimmen“ genau einmal

### Requirement: KI-Zustimmung unter Mehr verwalten

Unter „Mehr → Datenschutz“ MUST der Schalter „Fotos und Texte an OpenAI senden“ den Serverstand zeigen. Einschalten MUST den Zustimmungsdialog zeigen, Ausschalten MUST ohne Rückfrage widerrufen; ein Fehler beim Widerruf MUST den Schalter zurücksetzen und einen Hinweis zeigen. Beim Laden steht ein Aktivitätsindikator statt des Schalters; offline oder nach einem Ladefehler MUST der Schalter deaktiviert sein und „Online erforderlich“ zeigen.

#### Scenario: Widerruf unter Mehr

- **GIVEN** der Schalter „Fotos und Texte an OpenAI senden“ ist an
- **WHEN** der Nutzer ihn ausschaltet
- **THEN** widerruft die App die Zustimmung ohne Rückfrage, und die nächste KI-Aktion zeigt wieder den Dialog

#### Scenario: Widerruf schlägt fehl

- **GIVEN** der Server ist nicht erreichbar
- **WHEN** der Nutzer den Schalter ausschaltet
- **THEN** steht der Schalter wieder auf an, und die App zeigt einen Hinweis

#### Scenario: Schalter offline

- **GIVEN** das Konto ist ohne Verbindung geöffnet
- **WHEN** der Nutzer „Mehr → Datenschutz“ öffnet
- **THEN** ist der Schalter deaktiviert und die Zeile zeigt „Online erforderlich“
