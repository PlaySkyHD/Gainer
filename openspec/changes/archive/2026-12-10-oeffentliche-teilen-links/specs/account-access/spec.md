## MODIFIED Requirements

### Requirement: Isolation fachlicher Daten

Das System MUST alle Listen-, Detail-, Schreib-, Synchronisations-, Analyse- und KI-Zugriffe auf die fachlichen Daten des authentifizierten Nutzers begrenzen. Einzige Ausnahme sind Teilen-Links (Capability `sharing`): Ein anonymer Aufruf von `/s/{token}` zeigt nur die Nur-Lese-Momentaufnahme, die der Eigentümer bewusst veröffentlicht hat, und keine weiteren Daten.

#### Scenario: Nutzergebundene Liste

- **GIVEN** Nutzer A und Nutzer B besitzen jeweils fachliche Datensätze
- **WHEN** Nutzer A eine Liste dieser Datensätze abruft
- **THEN** enthält die Antwort ausschließlich Datensätze von Nutzer A

#### Scenario: Fremde Ressourcen-ID lesen

- **GIVEN** Nutzer A ist authentifiziert und verwendet die Ressourcen-ID eines Datensatzes von Nutzer B
- **WHEN** Nutzer A den Datensatz direkt abruft
- **THEN** antwortet die API mit `404 Not Found` und gibt weder Inhalt noch Eigentümer preis

#### Scenario: Fremde Ressource verändern

- **GIVEN** Nutzer A ist authentifiziert und verwendet die Ressourcen-ID eines Datensatzes von Nutzer B
- **WHEN** Nutzer A eine Änderung oder Löschung anfordert
- **THEN** antwortet die API mit `404 Not Found` und der Datensatz von Nutzer B bleibt unverändert

#### Scenario: Anonymer Aufruf eines Teilen-Links zeigt nur die Momentaufnahme des Eigentümers

- **GIVEN** Nutzer A hat für ein Training einen Teilen-Link erstellt und danach ein weiteres Training erfasst
- **WHEN** ein Besucher ohne Anmeldung `/s/<token>` aufruft
- **THEN** zeigt die Seite nur das geteilte Training aus der Momentaufnahme, nicht das spätere Training und keine Kontodaten

## ADDED Requirements

### Requirement: Teilen-Links in Löschung, Export, Widerruf und Deaktivierung

Kontolöschung, Widerruf der Gesundheits-Einwilligung, Löschanfrage und Deaktivierung durch einen Admin MUST alle Teilen-Links des Kontos in derselben Transaktion löschen; der Löschwächter MUST `share_links` kennen. Der Export SHALL `shareLinks` mit `kind`, Bezug, `title`, gewählten Inhalten, `displayName`, `createdAt` und `expiresAt` enthalten, ohne Token, Hash und Momentaufnahme. Admins MUST NOT Teilen-Links anderer Konten über API, App oder MCP sehen.

#### Scenario: Widerruf entfernt Links
- **GIVEN** ein Konto mit zwei aktiven Teilen-Links
- **WHEN** die App `DELETE /api/v1/account/health-consent` sendet
- **THEN** sind beide Zeilen gelöscht und beide Seiten liefern 404

#### Scenario: Deaktivierung durch einen Admin
- **GIVEN** ein Konto mit einem aktiven Teilen-Link
- **WHEN** ein Admin das Konto deaktiviert
- **THEN** ist der Link gelöscht und seine Seite liefert 404

#### Scenario: Export ohne Token
- **GIVEN** ein Nutzer hat einen Teilen-Link für einen Tag
- **WHEN** er den Export anfordert
- **THEN** enthält `shareLinks` den Link mit Art, Datum, Titel, Inhalten und Ablauf, aber weder Token noch Hash noch Momentaufnahme

#### Scenario: Admin sieht keine Teilen-Links anderer Konten
- **GIVEN** Nutzer A hat einen Teilen-Link, Nutzer B ist Admin
- **WHEN** Nutzer B `GET /api/v1/share-links` und alle Admin-Routen aufruft
- **THEN** enthält keine Antwort den Link von Nutzer A

### Requirement: Öffentliche Teilen-Seiten als anonyme Routen

`GET /s/{token}` und `GET /s/og.png` SHALL die einzigen anonymen Routen der Teilen-Links sein; beide MUST die Policy `SharePage` (60 Aufrufe pro Minute je IP) tragen und im Routen-Wächter der Gesundheits-Einwilligung sowie in der Liste anonymer Aktionen des Architekturtests stehen.

#### Scenario: Anonyme Routen gelistet
- **WHEN** der Routen-Wächtertest und der Architekturtest laufen
- **THEN** sind `GET /s/{token}` und `GET /s/og.png` als anonym gelistet und tragen `SharePage`
