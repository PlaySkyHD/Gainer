# sharing Specification

## Purpose

Öffentliche Teilen-Links: Der Nutzer veröffentlicht bewusst eine Nur-Lese-Momentaufnahme eigener Daten (Krafttraining oder Tag) unter `/s/<token>` für Menschen ohne Konto, wählt Inhalte und Ablauf und beendet Links in der App oder über den KI-Assistenten. Die Capability umfasst Erstellen, Verwalten, Momentaufnahme, die serverseitig gerenderte Seite, ihre Sicherheits- und Datenschutzgrenzen und die Einstiege in der App.

## Requirements

### Requirement: Teilen-Link erstellen

`POST /api/v1/share-links` SHALL für den Nutzer der Sitzung einen Link für ein eigenes beendetes Training (`kind = workout`) oder einen eigenen Tag (`kind = day`) erstellen und mit 201 `id`, `path` (`/s/` + 22 Zeichen Base64Url aus 128 Bit Zufall), `title` und `expiresAt` liefern. Fremde, unbekannte, gelöschte oder laufende Trainings MUST 404 `share_link_not_found` liefern, Tage ohne Training, Ernährungseintrag, Wasser und Aktivität 404 `share_link_day_empty`.

#### Scenario: Link für ein Training
- **GIVEN** Nutzer A hat das beendete Training „Push A“
- **WHEN** die App `POST /api/v1/share-links` mit `kind = workout`, der Id des Trainings und `expiresInDays = 30` sendet
- **THEN** antwortet die API mit 201, `path` beginnt mit `/s/` und endet auf 22 Zeichen, und `expiresAt` liegt 30 Tage nach dem Erstellen

#### Scenario: Fremdes Training
- **GIVEN** Nutzer B kennt die Id eines Trainings von Nutzer A
- **WHEN** Nutzer B dafür einen Link erstellen will
- **THEN** antwortet die API mit 404 `share_link_not_found` und es entsteht kein Link

#### Scenario: Leerer Tag
- **GIVEN** Nutzer A hat am 2026-12-01 weder Training noch Ernährungseintrag noch Wasser noch Aktivität
- **WHEN** die App einen Link für diesen Tag erstellen will
- **THEN** antwortet die API mit 404 `share_link_day_empty` und es entsteht kein Link

### Requirement: Token nur als Hash

Das System MUST vom Token nur den SHA-256-Hash speichern. Das Token MUST nur in der Antwort auf das Erstellen erscheinen und MUST NOT in Liste, Export, Logs, Traces oder Fehlermeldungen stehen. Die Verwaltung zeigt einen Link nicht erneut an.

#### Scenario: Datenbank ohne Token
- **GIVEN** Nutzer A hat einen Link erstellt
- **WHEN** die Tabelle `share_links` gelesen wird
- **THEN** enthält keine Spalte das Token, und `TokenHash` ist der SHA-256 des Tokens

#### Scenario: Liste ohne Adresse
- **WHEN** die App `GET /api/v1/share-links` aufruft
- **THEN** enthält jede Zeile `id`, `kind`, Bezug, `title`, gewählte Inhalte, `displayName`, `createdAt` und `expiresAt`, aber weder Token noch Pfad

### Requirement: Ablauf, Liste und Beenden

`expiresInDays` MUST 7, 30 oder null (bis beendet) sein, sonst 400 `share_link_invalid`. `GET /api/v1/share-links` SHALL die aktiven Links des Nutzers, neueste zuerst, liefern. `DELETE /api/v1/share-links/{id}` SHALL den Link samt Momentaufnahme sofort löschen und 204 liefern; fremde oder unbekannte Ids MUST 404 liefern.

#### Scenario: Beenden
- **GIVEN** Nutzer A hat einen aktiven Link
- **WHEN** die App `DELETE /api/v1/share-links/{id}` sendet
- **THEN** antwortet die API mit 204, die Zeile ist gelöscht und `/s/<token>` liefert 404

#### Scenario: Fremden Link beenden
- **GIVEN** Nutzer B kennt die Id eines Links von Nutzer A
- **WHEN** Nutzer B ihn beenden will
- **THEN** antwortet die API mit 404 und der Link bleibt gültig

#### Scenario: Ungültiger Ablauf
- **WHEN** die App `expiresInDays = 14` sendet
- **THEN** antwortet die API mit 400 `share_link_invalid` und es entsteht kein Link

### Requirement: Grenzen für Teilen-Links

Ein Konto MUST höchstens 50 aktive Links haben; der 51. MUST mit 409 `share_link_limit_reached` scheitern, auch bei parallelen Anfragen. Das Erstellen MUST auf 30 Anfragen pro Stunde je Nutzer begrenzt sein (429). Der Anzeigename MUST getrimmt höchstens 40 UTF-16-Einheiten haben, leer wird null.

#### Scenario: 51. aktiver Link
- **GIVEN** Nutzer A hat 50 aktive Links, Nutzer B keinen
- **WHEN** Nutzer A einen weiteren erstellt
- **THEN** antwortet die API mit 409 `share_link_limit_reached`, und Nutzer B kann weiterhin Links erstellen

#### Scenario: Zu langer Anzeigename
- **WHEN** die App einen Anzeigenamen mit 41 Zeichen sendet
- **THEN** antwortet die API mit 400 `share_link_invalid`

#### Scenario: Anzeigename mit Emoji
- **WHEN** der Nutzer im Teilen-Sheet 25 Emoji als Anzeigenamen eingibt
- **THEN** nimmt das Feld nur 20 an, weil App und Server 40 UTF-16-Einheiten zählen, und der Server nimmt den Namen an

### Requirement: Öffentliche Seite eines Links

`GET /s/{token}` SHALL ohne Anmeldung die gerenderte Momentaufnahme mit 200 liefern. Falsches Format, unbekannter Hash, abgelaufener oder beendeter Link und ein Link eines nicht aktiven Kontos MUST dieselbe byte-gleiche 404-Seite „Dieser Link ist nicht mehr gültig.“ liefern. Ab dem 61. Aufruf pro Minute derselben IP MUST die Antwort 429 mit der Seite „Zu viele Aufrufe. Bitte gleich noch einmal versuchen.“ sein.

#### Scenario: Gleiche 404-Seite
- **GIVEN** ein unbekanntes Token, ein Token mit falschem Format, ein abgelaufener, ein beendeter Link und ein Link eines deaktivierten Kontos
- **WHEN** ein Browser jede Adresse aufruft
- **THEN** antwortet die API jeweils mit 404 und demselben Inhalt

#### Scenario: Rate Limit je IP
- **GIVEN** eine IP hat in dieser Minute 60 Seiten unter `/s/` abgerufen
- **WHEN** sie eine weitere abruft
- **THEN** antwortet die API mit 429 und der schlichten Seite, und eine andere IP erhält weiter 200

### Requirement: Sicherheits-Header der öffentlichen Seite

Jede Antwort unter `/s/` MUST eine CSP `default-src 'none'` mit Stil und Skript nur per SHA-256-Hash, `img-src 'self' data:`, `base-uri 'none'`, `form-action 'none'` und `frame-ancestors 'none'` tragen, dazu `X-Robots-Tag: noindex, nofollow, noarchive` und `Cache-Control: no-store` (Vorschaubild: `public, max-age=86400`). Die Seite MUST `<meta name="robots" content="noindex, nofollow, noarchive">` und `lang="de"` enthalten.

#### Scenario: Header einer gültigen Seite
- **WHEN** ein Browser `/s/<gültiges Token>` aufruft
- **THEN** trägt die Antwort die CSP mit `'sha256-` für `style-src` und `script-src`, `X-Robots-Tag: noindex, nofollow, noarchive` und `Cache-Control: no-store`
- **AND** die Hashes in der CSP passen zu Stil und Skript der Seite

### Requirement: Keine Kontodaten und keine fremden Hosts

Die Seite MUST NOT E-Mail, Konto-Id, Gerätenamen oder Ids von Trainings, Übungen oder Einträgen enthalten und MUST NOT Ressourcen von anderen Hosts laden: jedes `src` und `href` ist relativ, `data:` oder ein Anker; absolute Adressen in Meta-Angaben kommen aus der konfigurierten Server-Adresse, nie aus dem Host-Header.

#### Scenario: Seite ohne Kennungen
- **GIVEN** ein Link für ein Training mit bekannter Trainings-, Übungs- und Konto-Id und bekannter E-Mail
- **WHEN** die Seite abgerufen wird
- **THEN** kommt keiner dieser Werte im HTML vor, und alle `src`/`href` sind relativ, `data:` oder Anker

### Requirement: Momentaufnahme beim Erstellen

Das System MUST beim Erstellen eine Momentaufnahme (`schemaVersion: 1`, höchstens 256 KB, sonst 400 `share_link_too_large`) mit genau den Inhalten der Seite speichern. Spätere Änderungen an den Daten oder an Rechenregeln MUST NOT die Seite ändern. Ausgeblendete Inhalte MUST NOT in der Momentaufnahme stehen.

#### Scenario: Training nach dem Teilen geändert
- **GIVEN** Nutzer A hat einen Link für ein Training mit 100 kg × 5 erstellt
- **WHEN** er den Satz danach auf 110 kg ändert und die Seite aufgerufen wird
- **THEN** zeigt die Seite weiter 100 kg × 5

### Requirement: Wählbare Inhalte

Der Nutzer SHALL Notizen, Körpergewicht und Mahlzeiten ein- oder ausblenden; Standard ist Notizen aus, Körpergewicht aus, Mahlzeiten an. Ohne Körpergewicht MUST die Seite kein Gewicht, keine g/kg-Werte, keinen Richtwert je Mahlzeit, keine Zusammensetzung des Ziels und bei Übungen mit Körpergewichtsanteil kein Volumen und kein 1RM zeigen. Ohne Mahlzeiten MUST sie keine Lebensmittel, keine Mahlzeitenliste und kein Eiweiß je Mahlzeit zeigen.

#### Scenario: Körpergewicht ausgeblendet
- **GIVEN** ein Tag mit Gewicht 82,4 kg, Klimmzügen (Körpergewichtsanteil) und berechnetem Ziel
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder 82,4 noch Volumen oder 1RM der Klimmzüge noch die Zusammensetzung des Ziels, und die Seite nennt den Grund unter der Übung

#### Scenario: Mahlzeiten ausgeblendet
- **GIVEN** ein Tag mit dem Eintrag „Skyr“ zum Frühstück
- **WHEN** Nutzer A einen Link ohne Mahlzeiten erstellt
- **THEN** enthält die Momentaufnahme weder „Skyr“ noch Mahlzeitennamen, und die Kalorienkurve bleibt ohne Beschriftung

#### Scenario: Notizen ausgeblendet
- **GIVEN** ein Training mit einer Satznotiz
- **WHEN** Nutzer A einen Link ohne Notizen erstellt
- **THEN** enthält die Momentaufnahme die Notiz nicht

### Requirement: Ansicht Krafttraining

Die Seite eines Trainings SHALL Kopf (Art „Krafttraining“, Überschrift, Datum mit Start und Ende, bis zu drei Befunde), Kennzahlen (Dauer, Volumen, Arbeitssätze mit Aufwärmsätzen, Bestwerte), Muskelübersicht und je Übung eine Satztabelle zeigen. Überschrift: mit Bestwert „<Titel> mit neuem Bestwert in <Übung>“, sonst mit Vergleich „<Titel> mit <x> % mehr Volumen“ bzw. „weniger“, sonst „<Titel>“. Puls und Energie MUST fehlen.

#### Scenario: Überschrift mit Bestwert
- **GIVEN** ein Training „Push A“ mit neuem 1RM-Bestwert im Bankdrücken
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift „Push A mit neuem Bestwert in Bankdrücken“ und es gibt keine Energie-Kachel und keinen Puls

### Requirement: Muskelübersicht mit Körperkarte

Die Muskelübersicht SHALL die Körperkarte vorne und hinten mit Stufen und Farben der App (0, unter 4, 4–9, 10–20, über 20; höchste Stufe in Warnfarbe), eine Legende und eine Liste der Muskeln mit Sätzen absteigend samt beteiligten Übungen zeigen; Hilfsmuskeln zählen halb. Zeigen, Antippen oder Fokussieren eines Muskels in Karte oder Liste MUST Name, Sätze, Stufe und Übungen zeigen und Kartenbereich und Listenzeile gemeinsam hervorheben. Ohne Skript MUST die Liste alle Angaben enthalten.

#### Scenario: Muskel antippen
- **GIVEN** die Seite eines Trainings mit 4 Sätzen Bankdrücken
- **WHEN** der Besucher die Brust auf der Karte antippt
- **THEN** sind Brust auf der Karte und die Zeile „Brust“ in der Liste hervorgehoben und die Anzeige nennt 4 Sätze, Stufe und „Bankdrücken“

#### Scenario: Ohne Skript
- **GIVEN** der Browser führt kein Skript aus
- **WHEN** die Seite geladen wird
- **THEN** nennt die Liste jeden Muskel mit Sätzen, Stufe und Übungen

### Requirement: Satztabellen mit Vorwerten und Änderung

Je Übung SHALL die Tabelle Satz (Aufwärmsätze gekennzeichnet), kg × Wdh., RIR, 1RM ca. (Epley), Vorher und Änderung zeigen. Vorher ist der Vorwert derselben Position innerhalb des Satztyps nach `previousValuesFor`. Änderung: andere Gewichte die Gewichtsdifferenz („+2,5 kg“), sonst die Wiederholungsdifferenz („+1 Wdh.“), sonst „gleich“; ohne Vorwert „neu“, bei Aufwärmsätzen „–“.

#### Scenario: Änderung je Satz
- **GIVEN** Bankdrücken heute 82,5 kg × 5, 80 kg × 6 und 80 kg × 5; vorher 80 kg × 5, 80 kg × 5 und 80 kg × 5
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung „+2,5 kg“, „+1 Wdh.“ und „gleich“

### Requirement: Volumenvergleich mit dem letzten gleichen Training

Die Seite eines Trainings mit Plan SHALL je Übung das Volumen der Arbeitssätze im letzten früheren beendeten Training desselben Plans, heute und die Änderung in Prozent zeigen. Ohne Plan oder ohne früheres Training MUST der Vergleich entfallen.

#### Scenario: Vergleich desselben Plans
- **GIVEN** „Push A“ vom 1. Dezember mit 2.000 kg Bankdrücken und heute 2.200 kg aus demselben Plan
- **WHEN** die Seite gerendert wird
- **THEN** zeigt der Vergleich für Bankdrücken 2.000 kg, 2.200 kg und +10 %

#### Scenario: Ohne Plan
- **GIVEN** ein Training ohne Plan
- **WHEN** die Seite gerendert wird
- **THEN** gibt es keinen Volumenvergleich und keinen Befund zum Volumen

### Requirement: Ansicht Tag

Die Seite eines Tages SHALL Kopf (Art „Tag“, Überschrift aus Training, kcal und Eiweiß, Datum mit Trainings- oder Ruhetag), Kennzahlen, je Training des Tages die Abschnitte der Trainingsseite, Cardio als Kurzzeile, die Kalorienkurve mit Ziellinie, Makros mit Ziel und Anteilen, Eiweiß je Mahlzeit mit Richtwert 0,4 g/kg, Mahlzeiten, Wasser, Koffein mit Tagessumme und Restmenge zur Schlafenszeit sowie Schritte und aktive Energie zeigen. Fehlende Werte heißen „keine Angabe“, nicht 0.

#### Scenario: Tag mit Training
- **GIVEN** ein Tag mit „Push A“, 2.940 kcal bei 3.000 kcal Ziel und 172 g Eiweiß
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift „Push A, dazu 2.940 von 3.000 kcal und 172 g Eiweiß“ und der Trainingsteil zeigt die Abschnitte der Trainingsseite

#### Scenario: Tag ohne Schritte
- **GIVEN** ein Tag ohne Aktivitätsdaten
- **WHEN** die Seite gerendert wird
- **THEN** steht bei Schritten „keine Angabe“

### Requirement: Zusammensetzung des Tagesziels

Mit Körpergewicht und einem berechneten geltenden Ziel SHALL die Seite die Zusammensetzung wie im Herleitungs-Sheet der App zeigen: Grundumsatz, Alltag, Sport, Anpassung für das Ziel, Aktivitätsausgleich (falls an) und das geltende Ziel, als gestapelter Balken mit Erklärung je Teil und Strich „gegessen“. Bei einem von Hand gesetzten Ziel MUST nur „Ziel von Hand festgelegt“ stehen.

#### Scenario: Berechnetes Ziel mit Ausgleich
- **GIVEN** ein berechnetes Ziel mit Grundumsatz 1.800 kcal und ein Ausgleich von +150 kcal am Tag
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** nennt die Zusammensetzung Grundumsatz 1.800 kcal und eine Zeile „Ausgleich“ mit +150 kcal

### Requirement: Fuß und Vorschau der Seite

Der Fuß SHALL „Momentaufnahme vom …“, „Enthalten“, „Ausgeblendet“, „Sichtbar für alle mit diesem Link, bis … Nicht in Suchmaschinen.“ (bzw. „bis du ihn beendest“) und den Anzeigenamen bzw. „Geteilt über Gainer“ zeigen. Die Seite MUST `og:title` (Überschrift), `og:description` (Art und Datum) und `og:image` (festes Gainer-Bild `/s/og.png` ohne persönliche Daten) tragen.

#### Scenario: Ohne Anzeigename
- **GIVEN** ein Link ohne Anzeigename, gültig bis 9. Januar
- **WHEN** die Seite gerendert wird
- **THEN** nennt der Fuß „Geteilt über Gainer“ und „bis 9. Januar 2027“

### Requirement: Seite auf schmalen Bildschirmen

Die Seite SHALL bis 640 px einspaltig und darüber zweispaltig sein, bei 375 px ohne waagerechtes Scrollen der Seite; Tabellen scrollen in ihrer Karte. Sie MUST Hell und Dunkel nach Systemeinstellung, Systemschrift, eine Überschriften-Hierarchie, SVGs mit `role="img"` und `aria-label` und ohne Übergänge bei `prefers-reduced-motion` bieten.

#### Scenario: Schmale Breite
- **WHEN** die Seite bei 375 px Breite gerendert wird
- **THEN** ist die Seite nicht breiter als das Fenster, und breite Tabellen scrollen nur in ihrer Karte

### Requirement: Keine Tokens in Logs und Traces

Logs, Log-Scopes, exportierte Log-Attribute, Span-Namen und Span-Tags MUST NOT das Token eines Teilen-Links enthalten, weder bei gültigen noch bei ungültigen noch bei begrenzten Aufrufen; sie tragen die Routenvorlage `/s/{token}`.

#### Scenario: Aufrufe protokolliert
- **GIVEN** ein Logger, der alle Einträge und Scopes sammelt, ein OpenTelemetry-Log-Export und ein `ActivityListener`
- **WHEN** `/s/<token>` gültig, mit unbekanntem Token und über dem Rate Limit aufgerufen wird
- **THEN** enthält kein gesammelter Wert eines der Tokens, und das Log nennt `GET /s/{token}`

### Requirement: Aufräumen abgelaufener Links

Ein Hintergrunddienst SHALL stündlich alle Links aller Konten löschen, deren Ablauf vorbei ist.

#### Scenario: Abgelaufener Link
- **GIVEN** ein Link, dessen Ablauf vor einer Minute war, und ein Link ohne Ablauf
- **WHEN** der Aufräumdurchlauf läuft
- **THEN** ist der abgelaufene gelöscht und der andere bleibt

### Requirement: Vorwerte wie in der App

Der Server MUST Vorwerte wie `previousValuesFor` der App ermitteln. Die Fixture `contracts/fixtures/previous-values.json` MUST jede Quelle, unterschiedlich viele Aufwärmsätze, fehlende Vorwerte, dieselbe Übung zweimal, gelöschte und spätere Trainings abdecken und in Dart und C# grün sein.

#### Scenario: Aufwärmsätze verschoben
- **GIVEN** das Vortraining hat einen Aufwärmsatz vor drei Arbeitssätzen, das heutige zwei
- **WHEN** die Vorwerte ermittelt werden
- **THEN** erhält der zweite heutige Arbeitssatz den zweiten Arbeitssatz des Vortrainings, auf App und Server gleich

### Requirement: Körperkarte aus der App-Geometrie

Die Seite MUST die Körperkarte aus `src/Gainer.Api/Sharing/body-map.json` zeichnen, die `tool/export_body_map.dart` aus der Geometrie der App erzeugt. Ein Test MUST fehlschlagen, wenn die eingecheckte Datei von der Ausgabe des Generators abweicht, und den Befehl zum Neuerzeugen nennen.

#### Scenario: Geometrie geändert
- **GIVEN** ein Entwickler ändert eine Muskelform in `body_map_geometry.dart`, ohne neu zu erzeugen
- **WHEN** der Drift-Test läuft
- **THEN** schlägt er fehl und nennt `dart run tool/export_body_map.dart`

### Requirement: Teilen aus Training und Ernährungstag

Ein beendetes Training SHALL unter „Weitere Aktionen“ „Als Link teilen“ anbieten, ein laufendes MUST NOT. Der Ernährungstag SHALL unter „Weitere Aktionen“ „Tag als Link teilen“ anbieten. Beide öffnen das Teilen-Sheet mit Art und Titel, Abschnitt „Inhalte“ (feste Zeile, Schalter „Notizen“, „Körpergewicht“ und beim Tag „Mahlzeiten“), Abschnitt „Gültig“ mit „7 Tage“, „30 Tage“ (Standard) und „Bis beendet“, Feld „Anzeigename (optional)“, dem Hinweis auf die Öffentlichkeit und „Link erstellen“.

#### Scenario: Laufendes Training
- **GIVEN** ein Training läuft
- **WHEN** der Nutzer „Weitere Aktionen“ öffnet
- **THEN** fehlt „Als Link teilen“

#### Scenario: Standardwerte
- **WHEN** der Nutzer das Teilen-Sheet eines Tages öffnet
- **THEN** ist „30 Tage“ gewählt, „Notizen“ und „Körpergewicht“ sind aus und „Mahlzeiten“ ist an

### Requirement: Zustände des Teilen-Sheets

Ohne Verbindung MUST „Link erstellen“ deaktiviert sein mit „Ohne Verbindung nicht möglich.“. Das Sheet SHALL beim Öffnen den Sync anstoßen und bei offenen Änderungen „Noch nicht gesendete Änderungen fehlen im Link.“ zeigen; ist das Training noch nicht beim Server, „Das Training ist noch nicht beim Server. Bitte gleich noch einmal versuchen.“. 409 und 429 zeigen je einen Hinweis. Während der Anfrage MUST das Sheet nicht per Wischen schließbar sein.

#### Scenario: Leerer Tag im Sheet
- **GIVEN** der Server antwortet mit 404 `share_link_day_empty` und das Gerät hat keine ungesendeten Änderungen (offene Konflikte zählen nicht, ein neuer Versuch löst sie nicht)
- **WHEN** der Nutzer „Link erstellen“ für einen Tag tippt
- **THEN** zeigt das Sheet „An diesem Tag gibt es nichts zu teilen: kein Training, keine Einträge, kein Wasser und keine Aktivität.“ und „Link erstellen“ ist deaktiviert, bis sich der Sync-Stand ändert

#### Scenario: Leerer Tag mit ungesendeten Änderungen
- **GIVEN** der Server antwortet mit 404 `share_link_day_empty`, auf dem Gerät liegen aber noch ungesendete Änderungen
- **WHEN** der Nutzer „Link erstellen“ für einen Tag tippt
- **THEN** zeigt das Sheet „Der Tag ist noch nicht beim Server. Bitte gleich noch einmal versuchen.“ und „Link erstellen“ bleibt aktiv

#### Scenario: Zu viele Anfragen
- **GIVEN** der Server antwortet mit 429
- **WHEN** der Nutzer „Link erstellen“ tippt
- **THEN** zeigt das Sheet „Gerade zu viele Links erstellt. Bitte später noch einmal.“

#### Scenario: Ohne Verbindung
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** ist „Link erstellen“ deaktiviert und „Ohne Verbindung nicht möglich.“ steht darunter

#### Scenario: Obergrenze erreicht
- **GIVEN** der Server antwortet mit 409 `share_link_limit_reached`
- **WHEN** der Nutzer „Link erstellen“ tippt
- **THEN** zeigt das Sheet „Du hast 50 aktive Links. Beende einen unter Mehr › Geteilte Links.“

### Requirement: Link nach dem Erstellen

Nach dem Erstellen SHALL das Sheet den Link (Server-Adresse der App + `path`), „Gültig bis …“ und die Tasten „Teilen …“ (iOS-Teilen-Sheet), „Kopieren“ (mit Rückmeldung „Kopiert“) und „Seite ansehen“ (Browser) zeigen, dazu den Hinweis „Gainer zeigt den Link nur jetzt. Beenden kannst du ihn unter Mehr › Daten & Sync › Geteilte Links.“.

#### Scenario: Link erstellt
- **GIVEN** die App ist mit `https://api.gainer.example` konfiguriert
- **WHEN** der Server `path = /s/abcdefghijklmnopqrstuv` liefert
- **THEN** zeigt das Sheet `https://api.gainer.example/s/abcdefghijklmnopqrstuv` mit „Teilen …“, „Kopieren“ und „Seite ansehen“
