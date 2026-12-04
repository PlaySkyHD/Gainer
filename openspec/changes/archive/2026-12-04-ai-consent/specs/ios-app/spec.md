## MODIFIED Requirements

### Requirement: Datenschutz unter Mehr

Die App SHALL unter „Mehr“ in der Gruppe „Rechtliches“ die Zeile „Datenschutz“ zeigen; ein Tipp MUST die Unterseite „Datenschutz“ öffnen. Deren Zeile „Datenschutzerklärung“ MUST `MobileAppConfiguration.privacyPolicyUri` über `openExternalUrl` in einem Safari-View-Controller öffnen; die Gruppe „KI-Auswertung“ MUST den KI-Schalter mit einem auch bei Textgröße 2 lesbaren Fußtext zeigen. Die native Seite MUST nur `https` öffnen; Fehler erscheinen als Hinweis ohne Absturz.

#### Scenario: Datenschutz öffnen
- **GIVEN** die App ist mit dem API-Ursprung `https://api.gainer.example` konfiguriert
- **WHEN** der Nutzer unter „Mehr“ auf „Datenschutz“ und dann auf „Datenschutzerklärung“ tippt
- **THEN** öffnet die App `https://api.gainer.example/datenschutz`

#### Scenario: Öffnen schlägt fehl
- **GIVEN** die native Seite lehnt die URL ab oder kann sie nicht zeigen
- **WHEN** der Nutzer auf „Datenschutzerklärung“ tippt
- **THEN** zeigt die App einen Fehlerhinweis und bleibt bedienbar

#### Scenario: Kein https
- **WHEN** `openExternalUrl` eine URL mit dem Schema `http` erhält
- **THEN** lehnt die native Seite sie ab und öffnet nichts

#### Scenario: KI-Schalter auf der Unterseite
- **GIVEN** der Nutzer hat der KI-Auswertung zugestimmt
- **WHEN** er „Mehr → Datenschutz“ öffnet
- **THEN** zeigt die Gruppe „KI-Auswertung“ den Schalter „Fotos und Texte an OpenAI senden“ eingeschaltet

## ADDED Requirements

### Requirement: Datenschutzseite nennt die KI-Zustimmung

Der Abschnitt zu OpenAI auf `/datenschutz` MUST nennen, dass die App vor der ersten Nutzung nach der Zustimmung fragt und sie unter „Mehr → Datenschutz“ widerrufen werden kann.

#### Scenario: Zustimmung und Widerruf genannt
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite den Satz „Vor der ersten Nutzung fragt die App nach deiner Zustimmung; du kannst sie unter Mehr → Datenschutz widerrufen.“
