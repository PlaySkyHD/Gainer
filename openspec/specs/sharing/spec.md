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

Die Seite eines Trainings SHALL Kopf (Art „Krafttraining“, Überschrift, Datum mit Start und Ende, bis zu drei Befunde), Kennzahlen (Dauer, Volumen, Arbeitssätze mit Aufwärmsätzen, Bestwerte, Energie, mit Puls „Puls Ø“), Muskelübersicht und je Übung eine Satztabelle zeigen. Überschrift: mit Bestwert „<Titel> mit neuem Bestwert in <Übung>“, sonst mit Vergleich „<Titel> mit <x> % mehr Volumen“ bzw. „weniger“, sonst „<Titel>“.

#### Scenario: Überschrift mit Bestwert
- **GIVEN** ein Training „Push A“ mit neuem 1RM-Bestwert im Bankdrücken, ohne Energie und ohne Pulsreihe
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

### Requirement: Änderung bei Zeit und Strecke

Bei Sätzen auf Zeit oder Strecke SHALL die Spalte Änderung zuerst den Unterschied des Gewichts, dann der Strecke, dann der Dauer und sonst „gleich“ zeigen. Hat nur einer der beiden Sätze eine Strecke, oder haben beide keine und nur einer eine Dauer, MUST dort „–“ stehen.

#### Scenario: Leeres Gegenstück
- **GIVEN** Unterarmstütz mit 45 Sekunden heute und einem Vorwert ohne Werte, dazu ein Satz ohne Werte heute und 45 Sekunden als Vorwert
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung bei beiden Sätzen „–“

#### Scenario: Gleiche Strecke mit nur einer Dauer
- **GIVEN** Farmer's Walk heute mit 32 kg über 40 m in 45 Sekunden und vorher mit 32 kg über 40 m ohne Dauer
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung „gleich“

#### Scenario: Anderes Gewicht
- **GIVEN** Farmer's Walk heute mit 34 kg für 45 Sekunden und vorher mit 32 kg ohne Dauer und Strecke
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung „+2 kg“

### Requirement: Volumenvergleich mit dem letzten gleichen Training

Die Seite eines Trainings mit Plan SHALL je Übung das Volumen der Arbeitssätze im letzten früheren beendeten Training desselben Plans, heute und die Änderung in Prozent zeigen. Ohne Plan, ohne früheres Training oder ohne Übung mit Wiederholungen MUST der Vergleich entfallen; fehlen nur Übungen mit ausgeblendetem Körpergewicht, MUST der Hinweis darauf ohne Tabelle bleiben.

#### Scenario: Vergleich desselben Plans
- **GIVEN** „Push A“ vom 1. Dezember mit 2.000 kg Bankdrücken und heute 2.200 kg aus demselben Plan
- **WHEN** die Seite gerendert wird
- **THEN** zeigt der Vergleich für Bankdrücken 2.000 kg, 2.200 kg und +10 %

#### Scenario: Ohne Plan
- **GIVEN** ein Training ohne Plan
- **WHEN** die Seite gerendert wird
- **THEN** gibt es keinen Volumenvergleich und keinen Befund zum Volumen

#### Scenario: Nur Halte- und Trageübungen
- **GIVEN** ein schon geteiltes Training mit Plan, das nur Unterarmstütz und Farmer's Walk enthält, und ein früheres beendetes Training desselben Plans
- **WHEN** jemand den Link öffnet
- **THEN** gibt es keinen Volumenvergleich und beim Volumen kein „vorher 0 kg“

#### Scenario: Nur ausgeblendete Körpergewichtsübungen
- **GIVEN** ein Training mit Plan nur aus Klimmzügen, geteilt ohne Körpergewicht, und ein früheres beendetes Training desselben Plans
- **WHEN** die Seite gerendert wird
- **THEN** steht unter der Überschrift des Vergleichs nur der Hinweis auf das ausgeblendete Körpergewicht, ohne Tabelle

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

Ein beendetes Training SHALL unter „Weitere Aktionen“ „Als Link teilen“ anbieten, ein laufendes MUST NOT. Der Ernährungstag SHALL unter „Weitere Aktionen“ „Tag als Link teilen“ anbieten. Beide öffnen das Teilen-Sheet mit Art und Titel, „Inhalte“ (feste Zeile, Schalter „Notizen“, „Körpergewicht“, beim Tag „Mahlzeiten“, mit Pulsdaten „Puls“), „Gültig“ mit „7 Tage“, „30 Tage“ (Standard) und „Bis beendet“, „Anzeigename (optional)“, Hinweis auf die Öffentlichkeit und „Link erstellen“.

#### Scenario: Laufendes Training
- **GIVEN** ein Training läuft
- **WHEN** der Nutzer „Weitere Aktionen“ öffnet
- **THEN** fehlt „Als Link teilen“

#### Scenario: Standardwerte
- **WHEN** der Nutzer das Teilen-Sheet eines Tages öffnet
- **THEN** ist „30 Tage“ gewählt, „Notizen“ und „Körpergewicht“ sind aus und „Mahlzeiten“ ist an

#### Scenario: Training mit Pulsdaten
- **GIVEN** ein beendetes Training mit Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** steht der Schalter „Puls“ eingeschaltet unter „Inhalte“, und „Link erstellen“ sendet `includeHeartRate = true`

#### Scenario: Training ohne Pulsdaten
- **GIVEN** ein beendetes Training ohne Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** fehlt der Schalter „Puls“ und „Link erstellen“ sendet `includeHeartRate = false`

#### Scenario: Tag mit Puls in einem Training
- **GIVEN** an einem Tag hat ein beendetes Training eine Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet des Tages öffnet
- **THEN** steht der Schalter „Puls“ eingeschaltet unter „Inhalte“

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

### Requirement: Teilen-Link für Woche und Monat

`POST /api/v1/share-links` SHALL außerdem Links für eine abgeschlossene Woche (`kind = week`, `localDate` ist der Montag) und einen abgeschlossenen Monat (`kind = month`, `localDate` ist der Monatserste) des Nutzers der Sitzung erstellen. Ein anderes Datum oder ein nicht abgeschlossener Zeitraum MUST 400 `share_link_invalid` liefern, ein Zeitraum ohne Training, Cardio, Ernährungseintrag, Schritte und Gewicht 404 `share_link_period_empty`.

#### Scenario: Abgeschlossene Woche
- **GIVEN** heute ist Donnerstag, der 10. Dezember 2026, und Nutzer A hat in der Woche ab Montag, 30. November, trainiert
- **WHEN** die App einen Link mit `kind = week` und `localDate = 2026-11-30` erstellt
- **THEN** antwortet die API mit 201 und einem Pfad unter `/s/`

#### Scenario: Laufende Woche
- **GIVEN** heute ist Donnerstag, der 10. Dezember 2026
- **WHEN** die App einen Link mit `kind = week` und `localDate = 2026-12-07` erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid` und es entsteht kein Link

#### Scenario: Kein Monatserster
- **WHEN** die App einen Link mit `kind = month` und `localDate = 2026-11-15` erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid`

#### Scenario: Leerer Monat
- **GIVEN** Nutzer A hat im Oktober 2026 keine Daten
- **WHEN** die App einen Link für diesen Monat erstellen will
- **THEN** antwortet die API mit 404 `share_link_period_empty` und es entsteht kein Link

#### Scenario: Fremde Daten zählen nicht
- **GIVEN** nur Nutzer B hat im November 2026 trainiert
- **WHEN** Nutzer A einen Link für November erstellen will
- **THEN** antwortet die API mit 404 `share_link_period_empty`

### Requirement: Ansicht Woche

Die Seite einer Woche SHALL zeigen: Kopf (Art „Woche“, Überschrift aus Krafttrainings, Cardio und Eiweiß-Tagen, Zeitraum, Befunde Bestwert und Volumen zur Vorwoche), Kennzahlen, „Die Woche Tag für Tag“ (Kalorien im Ziel bei ±5 %), „Makros je Tag“ mit Strich am Tagesziel, „Kurz erklärt“, „Muskeln der Woche“, „Eiweißquellen“ und „Einheiten“ mit Energie und ihrer Herkunft.

#### Scenario: Überschrift der Woche
- **GIVEN** eine Woche mit 4 Krafttrainings, 2 Läufen und Eiweiß im Ziel an 6 von 7 erfassten Tagen
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift „KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen“

#### Scenario: Tag knapp im Ziel
- **GIVEN** ein Tag mit 3.140 kcal bei 3.000 kcal Ziel
- **WHEN** die Seite gerendert wird
- **THEN** steht bei diesem Tag „im Ziel“, bei 3.160 kcal „darüber“

#### Scenario: Muskeln im Bereich
- **GIVEN** eine Woche mit 9 trainierten Muskeln, davon 5 mit 10 bis 20 Sätzen
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift von „Muskeln der Woche“ „5 von 9 Muskeln im Bereich von 10 bis 20 Sätzen“

#### Scenario: Energie einer Einheit
- **GIVEN** ein Lauf mit 420 kcal von der Apple Watch und ein Krafttraining ohne Energie
- **WHEN** die Seite gerendert wird
- **THEN** zeigt „Einheiten“ beim Lauf „420 kcal · Apple Watch“ und beim Krafttraining „keine Angabe“

### Requirement: Kurz erklärt

Der Abschnitt „Kurz erklärt“ SHALL je Thema einen Satz zeigen: Kalorien (Ø, Ziel, Summe der Abweichung, „rund x g Körperfett“ bei 7.700 kcal je kg), Eiweiß (Ø, Tage unter 90 % des Ziels), Kohlenhydrate (Ø, höchster Tag mit Training), Fett (Ø mit Ziel) und Erfasst (Tage, Ø Mahlzeiten, Median der ersten und letzten Uhrzeit). Ohne Daten MUST die Zeile fehlen; Tage ohne Eintrag MUST NOT als 0 zählen.

#### Scenario: Kalorien unter dem Ziel
- **GIVEN** fünf erfasste Tage mit je 300 kcal unter dem Ziel und zwei Tage ohne Eintrag
- **WHEN** die Seite gerendert wird
- **THEN** nennt die Zeile Kalorien 1.500 kcal unter dem Ziel und „rund 190 g Körperfett“, und der Ø rechnet nur über die fünf Tage

#### Scenario: Woche ohne Ernährung
- **GIVEN** eine Woche mit Training, aber ohne Ernährungseintrag
- **WHEN** die Seite gerendert wird
- **THEN** fehlt „Kurz erklärt“ ganz

### Requirement: Ansicht Monat

Die Seite eines Monats SHALL zeigen: Kopf (Art „Monat“, Überschrift aus Trainings, Cardio und mit Körpergewicht der Änderung, Befunde Kraftsteigerung, Gewichtstempo und Einheiten je Woche), Kennzahlen, Kalender Mo–So (Kraft als Fläche nach Volumen, Cardio als Punkt), „Volumen je Woche“, „Grundübungen“ (fünf mit den meisten Arbeitssätzen, 1RM ca. erste und letzte Einheit), „Gewicht“ mit 7-Tage-Schnitt und Zielkorridor, „Ernährung im Schnitt“ und mit dem Schalter die Eiweißquellen des Monats.

#### Scenario: Überschrift des Monats
- **GIVEN** ein November mit 15 Krafttrainings, 8 Läufen und einem 7-Tage-Schnitt von 81,2 kg am Anfang und 82,0 kg am Ende
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** lautet die Überschrift „November: 15 Trainings, 8 Läufe, 0,8 kg zugelegt“, ohne Körpergewicht „November: 15 Trainings, 8 Läufe“

#### Scenario: Grundübung gesteigert
- **GIVEN** im November war Bankdrücken die Übung mit den meisten Arbeitssätzen, 1RM ca. in der ersten Einheit 100 kg und in der letzten 105 kg
- **WHEN** die Seite gerendert wird
- **THEN** zeigt „Grundübungen“ Bankdrücken mit 100 kg, 105 kg und „+5 %“, und ein Befund nennt die Steigerung

#### Scenario: Ernährung teilweise erfasst
- **GIVEN** ein November mit Einträgen an 24 von 30 Tagen
- **WHEN** die Seite gerendert wird
- **THEN** steht bei „Ernährung im Schnitt“ „an 24 von 30 Tagen erfasst“ und die Mittelwerte rechnen nur über diese 24 Tage

### Requirement: Inhalte von Woche und Monat

Woche und Monat SHALL nur die Schalter „Eiweißquellen“ (gespeichert als Mahlzeiten, Standard an) und „Körpergewicht“ (Standard aus) haben. Notizen MUST aus bleiben. Ohne Eiweißquellen MUST die Momentaufnahme keine Lebensmittelnamen enthalten. Ohne Körpergewicht MUST sie kein Gewicht, keine g/kg-Werte, keinen Gewichtsabschnitt, keine Gewichtsbefunde und kein Volumen von Übungen mit Körpergewichtsanteil enthalten.

#### Scenario: Woche ohne Eiweißquellen
- **GIVEN** eine Woche mit „Skyr“ als größter Eiweißquelle
- **WHEN** Nutzer A einen Link ohne Eiweißquellen erstellt
- **THEN** enthält die Momentaufnahme „Skyr“ nicht und die Seite zeigt keinen Abschnitt „Eiweißquellen“

#### Scenario: Monat ohne Körpergewicht
- **GIVEN** ein Monat mit Wiegungen und einem aktiven Körperziel
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder Gewichte noch Ziel, und Kopf, Kennzahlen und Befunde nennen kein Gewicht

### Requirement: Teilen aus Wochenrückschau und Monatsansicht

Die Wochenrückschau SHALL am Ende die Taste „Woche als Link teilen“ zeigen; in einer Woche, die der Server als leer ablehnt (etwa nur Wasser), MUST sie fehlen. Der Kopf der Monatsansicht SHALL für vergangene Monate ein Teilen-Symbol (VoiceOver „Monat als Link teilen“) zeigen, für den laufenden Monat MUST es fehlen. Das Symbol MUST NOT den Monatsnamen mitten im Wort umbrechen lassen.

#### Scenario: Laufender Monat
- **GIVEN** der Kalender zeigt den laufenden Monat
- **WHEN** der Nutzer den Kopf der Monatsansicht ansieht
- **THEN** fehlt das Teilen-Symbol, und für den Vormonat ist es da

#### Scenario: Monatsname bleibt ganz
- **GIVEN** der Kalender zeigt „September 2026“ auf 320 pt Breite oder mit Textgröße 1,3
- **WHEN** das Teilen-Symbol im Kopf steht
- **THEN** steht „Heute“ in eigener Zeile darunter und kein Wort des Monatsnamens bricht um

#### Scenario: Woche nur mit Wasser
- **GIVEN** in der Vorwoche wurde nur Wasser erfasst
- **WHEN** der Nutzer die Wochenrückschau bis zum Ende ansieht
- **THEN** fehlt „Woche als Link teilen“

### Requirement: Teilen-Sheet für Woche und Monat

Beide Einstiege SHALL das Teilen-Sheet mit Art „Woche“ bzw. „Monat“ und den Schaltern „Eiweißquellen“ und „Körpergewicht“ öffnen, ohne „Notizen“. Bei 404 `share_link_period_empty` MUST das Sheet „In diesem Zeitraum gibt es nichts zu teilen.“ zeigen.

#### Scenario: Sheet einer Woche
- **WHEN** der Nutzer „Woche als Link teilen“ tippt
- **THEN** zeigt das Sheet die Art „Woche“ mit dem Zeitraum, „Eiweißquellen“ ist an, „Körpergewicht“ ist aus und „Notizen“ fehlt

#### Scenario: Leerer Zeitraum im Sheet
- **GIVEN** der Server antwortet beim Anlegen mit 404 `share_link_period_empty`
- **WHEN** das Sheet den Fehler zeigt
- **THEN** steht dort „In diesem Zeitraum gibt es nichts zu teilen.“ ohne Taste zum Wiederholen

### Requirement: Schalter „Puls“

Training, Tag und Cardio SHALL den Schalter „Puls“ (`includeHeartRate`) kennen, Woche und Monat MUST ihn als aus speichern. Gespeichert wird, was die Seite zeigt: an nur mit Schalter und Pulsdaten in einem geteilten Training bzw. der Einheit. Fehlt das Feld in der REST-Anfrage, MUST es als aus gelten. Ohne wirksamen Puls MUST Momentaufnahme und Seite keinen Pulswert enthalten. Der Fuß nennt „Puls“ unter „Enthalten“, wenn die Seite Puls zeigt, und nie unter „Ausgeblendet“.

#### Scenario: Training mit Puls
- **GIVEN** Nutzer A hat das beendete Training „Push A“ mit Pulsreihe
- **WHEN** die App einen Link mit `includeHeartRate = true` erstellt
- **THEN** zeigt die Liste `includeHeartRate = true` und der Fuß der Seite nennt „Puls“ unter „Enthalten“

#### Scenario: Puls ausgeschaltet
- **GIVEN** dasselbe Training mit Pulsreihe
- **WHEN** die App einen Link mit `includeHeartRate = false` erstellt
- **THEN** enthält die Momentaufnahme kein Pulsobjekt (`heartRate`) und keinen bpm-Wert, nur `include.heartRate = false`, die Seite keinen Pulsabschnitt und der Fuß kein „Puls“, und die übrigen Abschnitte sind dieselben wie mit Puls

#### Scenario: Training ohne Pulsdaten
- **GIVEN** ein beendetes Training ohne Pulsreihe
- **WHEN** ein Link mit `includeHeartRate = true` entsteht
- **THEN** speichert der Link `includeHeartRate = false` und die Seite zeigt keinen Puls

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Training mit Pulsreihe
- **WHEN** eine App `POST /api/v1/share-links` ohne `includeHeartRate` sendet
- **THEN** gilt der Schalter als aus und die Seite zeigt keinen Puls

#### Scenario: Cardio ohne Pulsdaten
- **GIVEN** ein Lauf ohne Pulsreihe und ohne Ø-Puls
- **WHEN** ein Link mit `includeHeartRate = true` entsteht
- **THEN** speichert der Link `includeHeartRate = false`

### Requirement: Energie im geteilten Training

Die Kennzahlen eines geteilten Trainings, auch im Trainingsteil eines Tages, SHALL die Kachel „Energie“ mit dem gespeicherten Wert aus #820 und seiner Herkunft wie in der App zeigen; eine Schätzung MUST „≈“ vor dem Wert tragen. Ohne Energie MUST die Kachel fehlen. Eine Schätzung erscheint nur mit eingeschaltetem Körpergewicht (Anforderung „Geschätzte Energie nur mit Körpergewicht“).

#### Scenario: Geschätzte Energie
- **GIVEN** ein Training mit 295 kcal, Methode `met`, und eingeschaltetem Körpergewicht
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Gemessene Energie
- **GIVEN** ein Training mit 412 kcal, Methode `watch`, und ausgeblendetem Körpergewicht
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „412 kcal“ mit „Energie, Apple Watch“

#### Scenario: Ohne Energie
- **GIVEN** ein Training ohne Energie
- **WHEN** die Seite gerendert wird
- **THEN** fehlt die Kachel „Energie“

### Requirement: Satzabstand je Übung

Jede Übungskarte SHALL „Satzabstand Ø m:ss“ zeigen: (letzter − erster Abhak-Zeitpunkt) / (Anzahl − 1) der Arbeitssätze mit `CompletedAtUtc`, auf ganze Sekunden gerundet (half away from zero). Mit weniger als zwei Zeitpunkten MUST die Zeile fehlen. Der Satzabstand hängt nicht vom Schalter „Puls“ ab.

#### Scenario: Drei Arbeitssätze
- **GIVEN** Bankdrücken mit Arbeitssätzen, abgehakt um 18:10:00, 18:12:10 und 18:14:35, und einem Aufwärmsatz um 18:08:00
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Karte „Satzabstand Ø 2:18“ (275 s / 2 = 137,5 s, gerundet 138 s)

#### Scenario: Ein Zeitpunkt
- **GIVEN** eine Übung mit nur einem abgehakten Arbeitssatz
- **WHEN** die Seite gerendert wird
- **THEN** fehlt die Zeile „Satzabstand Ø“

### Requirement: Puls im geteilten Training

Mit wirksamem Puls SHALL die Seite, auch im Trainingsteil eines Tages, zeigen: Kachel „Puls Ø“ mit „max. …“, je Arbeitssatz eine Mini-Kurve von 40 s vor bis 90 s nach dem Abhaken, „Puls über das ganze Training“ mit Sätzen als Flächen, die Sätze der Übung mit dem höchsten Spitzenpuls übereinandergelegt und „Erholung je Übung“. Alle Werte MUST aus `WorkoutHeartRate.Analyze` stammen und mit `get_workout_summary` übereinstimmen.

#### Scenario: Werte wie im Assistenten
- **GIVEN** ein Training mit Pulsreihe, Ø 118 bpm, Max 164 bpm, Bankdrücken mit Ø Spitze 142 bpm und Ø Erholung 31 bpm
- **WHEN** ein Link mit Puls entsteht und `get_workout_summary` für dasselbe Training gelesen wird
- **THEN** zeigt die Seite „118 bpm“ mit „Puls Ø, max. 164 bpm“ und bei Bankdrücken „Spitze Ø 142 bpm · Abfall nach 60 s Ø 31 bpm“, und die Momentaufnahme enthält dieselben Zahlen wie `get_workout_summary`

#### Scenario: Höchster Satz
- **GIVEN** der zweite Arbeitssatz Kniebeugen hat mit 171 bpm den höchsten Spitzenpuls, Startpuls 104 bpm
- **WHEN** die Seite gerendert wird
- **THEN** steht „Satz 2 in Kniebeugen trieb den Puls am höchsten: 104 → 171 bpm“ über den übereinandergelegten Kurven der Kniebeugen-Arbeitssätze

#### Scenario: Tag mit Training mit Puls
- **GIVEN** ein Tag mit einem Training mit Pulsreihe und Energie
- **WHEN** ein Link für den Tag mit Puls entsteht
- **THEN** zeigt der Trainingsteil dieselben Puls- und Energieinhalte wie die Seite des Trainings

### Requirement: Teilen-Link für eine Cardio-Einheit

`POST /api/v1/share-links` SHALL Links für eine eigene Cardio-Einheit (`kind = cardio`, `cardioSessionId`) mit Strecke oder Distanz erstellen; Liste und Kontoexport MUST `cardioSessionId` liefern. Fremde, unbekannte oder gelöschte Einheiten und eine aufgezeichnete Strecke, die bis 7 Tage nach dem Ende noch nicht beim Server liegt, MUST 404 `share_link_not_found` liefern, eine Einheit ohne Strecke und ohne Distanz 400 `share_link_invalid`.

#### Scenario: Lauf mit Strecke teilen
- **GIVEN** Nutzer A hat einen Lauf über 10 km mit hochgeladener Strecke
- **WHEN** die App `POST /api/v1/share-links` mit `kind = cardio` und der Id des Laufs sendet
- **THEN** antwortet die API mit 201 und einem Pfad unter `/s/`, und die Liste zeigt den Link mit `kind = cardio` und derselben `cardioSessionId`

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer B kennt die Id eines Laufs von Nutzer A
- **WHEN** Nutzer B dafür einen Link erstellen will
- **THEN** antwortet die API mit 404 `share_link_not_found` und es entsteht kein Link

#### Scenario: Einheit ohne Strecke und ohne Distanz
- **GIVEN** Nutzer A hat eine Einheit auf dem Crosstrainer ohne Distanz
- **WHEN** die App dafür einen Link erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid`

#### Scenario: Strecke noch nicht beim Server
- **GIVEN** ein Lauf von gestern mit aufgezeichneter Strecke, die noch nicht hochgeladen ist
- **WHEN** die App dafür einen Link erstellen will
- **THEN** antwortet die API mit 404 `share_link_not_found`, und nach dem Hochladen entsteht der Link mit Streckenlinie

#### Scenario: Strecke nach 7 Tagen nicht da
- **GIVEN** ein Lauf, der vor 8 Tagen endete, mit aufgezeichneter Strecke, die nie hochgeladen wurde, und 8,0 km Distanz
- **WHEN** die App dafür einen Link erstellt
- **THEN** antwortet die API mit 201, und die Seite zeigt Kopf und Splits ohne Streckenlinie und ohne Höhenprofil

#### Scenario: Ungültige Bezüge
- **WHEN** die App `kind = cardio` ohne `cardioSessionId` oder zusätzlich mit `workoutId` oder `localDate` sendet
- **THEN** antwortet die API mit 400 `share_link_invalid`

### Requirement: Verdeckte Strecke

Die Momentaufnahme MUST NOT geografische Koordinaten enthalten. Punkte mit weniger als 200 m Luftlinie zu Start oder Ziel der Strecke MUST in Linie und Momentaufnahme fehlen, in allen Abschnitten; keine gezeichnete Verbindung MUST näher als 200 m an Start oder Ziel kommen. Der Rest SHALL auf höchstens 500 Punkte vereinfacht in Metern relativ zu seiner Bounding Box stehen, Kilometermarken nur außerhalb der verdeckten Bereiche. Distanz, Splits und Zeiten bleiben die der ganzen Einheit.

#### Scenario: Runde ab der Haustür
- **GIVEN** ein Rundlauf über 10 km, der an derselben Stelle beginnt und endet und nach 5 km noch einmal an ihr vorbeiführt
- **WHEN** Nutzer A ihn teilt
- **THEN** enthält die Momentaufnahme keinen Punkt, der näher als 200 m an Start oder Ziel liegt, auch nicht vom Durchgang nach 5 km, keine Breiten- oder Längengrade und höchstens 500 Punkte
- **AND** die Seite zeigt 10 km und alle 10 Splits

#### Scenario: Strecke ganz im verdeckten Bereich
- **GIVEN** 30 Runden auf einer 400-m-Bahn, deren Punkte alle näher als 200 m an Start oder Ziel liegen
- **WHEN** Nutzer A die Einheit teilt
- **THEN** enthält die Momentaufnahme keinen Streckenpunkt, und die Seite zeigt statt der Linie „Die Strecke liegt ganz im verdeckten Bereich um Start und Ziel.“

#### Scenario: Kein Kartendienst
- **WHEN** ein Link für einen Lauf mit Strecke entsteht und seine Seite abgerufen wird
- **THEN** ruft der Server keinen externen Dienst, und alle `src` und `href` der Seite sind relativ, `data:` oder Anker

#### Scenario: Erstellungszeitpunkt mit den Ziffern eines Breitengrads
- **GIVEN** ein Lauf, dessen Strecke bei 47,1° Breite beginnt, und ein Erstellungszeitpunkt in Sekunde 47,1293961
- **WHEN** Nutzer A den Lauf teilt
- **THEN** enthält die Momentaufnahme außerhalb des Erstellungszeitpunkts weder „47.1“ noch einen anderen Breiten- oder Längengrad der Strecke

### Requirement: Ansicht Cardio

Die Seite einer Cardio-Einheit SHALL Sportart, Datum und Uhrzeit, Distanz (mit Strecke „· GPS“), aktive Zeit, Tempo Ø (auf dem Rad km/h), Anstieg und gemessene oder eingetragene Energie mit Herkunft zeigen. Mit Strecke folgen die Streckenlinie als SVG ohne Kartenhintergrund, nach Tempo gefärbt wie in der App mit Legende „Farbe der Linie: langsamer bis schneller“, die Splits mit hervorgehobenem schnellsten Kilometer, das Höhenprofil (höchstens 300 Punkte) und die Bestzeiten mit „Neue Bestzeit“.

#### Scenario: Lauf mit Bestzeit
- **GIVEN** ein Lauf über 10 km mit Strecke, Höhe und einer neuen Bestzeit über 5 km
- **WHEN** die Seite abgerufen wird
- **THEN** lautet die Überschrift „Laufen über 10 km mit neuer Bestzeit über 5 km“, und die Seite zeigt Streckenlinie, 10 Splits, Höhenprofil mit Anstieg und Abstieg und „Neue Bestzeit“ bei 5 km
- **AND** sie enthält weder die Id der Einheit noch Koordinaten

#### Scenario: Radfahrt
- **GIVEN** eine Fahrt „Rad draußen“ über 42,0 km in 1:30:00 aktiver Zeit
- **WHEN** die Seite abgerufen wird
- **THEN** steht das Tempo als „28 km/h“ und die Splits zeigen km/h statt min/km

#### Scenario: Einheit nur mit Distanz
- **GIVEN** eine Einheit auf dem Rad-Ergometer mit 20 km Distanz, ohne Strecke und mit Energie von der Apple Watch
- **WHEN** die Seite abgerufen wird
- **THEN** zeigt sie Kopf, Energie und, mit Puls, die Pulskarte, aber weder Streckenlinie noch Splits noch Höhenprofil

### Requirement: Inhalte einer Cardio-Einheit

Eine Cardio-Einheit SHALL die Schalter „Puls“ (Standard aus) und „Notizen“ (Standard aus) haben; Körpergewicht und Mahlzeiten MUST aus gespeichert werden. Der Fuß nennt unter „Enthalten“ Strecke, Splits, Höhe, Bestzeiten und Energie, soweit vorhanden. Ohne Notizen MUST die Momentaufnahme die Notiz der Einheit nicht enthalten.

#### Scenario: Notiz ausgeblendet
- **GIVEN** ein Lauf mit der Notiz „Knie zwickt“
- **WHEN** Nutzer A ihn ohne Notizen teilt
- **THEN** enthält die Momentaufnahme „Knie zwickt“ nicht, und der Fuß nennt „Notizen“ unter „Ausgeblendet“

#### Scenario: Körpergewicht und Mahlzeiten gesendet
- **WHEN** die App einen Cardio-Link mit `includeBodyWeight = true` und `includeMeals = true` erstellt
- **THEN** speichert der Link beide als aus

### Requirement: Puls in der geteilten Cardio-Einheit

Mit wirksamem Schalter „Puls“ SHALL die Seite Ø- und Max-Puls im Kopf, eine Karte „Puls“ mit Kurve über die aktive Zeit (höchstens 300 Punkte), Zielbereich bzw. Phasen als Band und „Im Zielbereich“ mit Zeit und Anteil sowie die Spalte „Puls“ in den Splits zeigen. Ohne wirksamen Puls MUST die Momentaufnahme keinen bpm-Wert enthalten, auch nicht je Split. Eine Einheit nur mit Ø-Puls ohne Reihe zeigt nur den Ø-Puls.

#### Scenario: Lauf mit Puls und Zielbereich
- **GIVEN** ein Lauf mit Pulsreihe und Zielbereich 140–155 bpm
- **WHEN** Nutzer A ihn mit Puls teilt
- **THEN** zeigt die Seite die Pulskurve mit dem Band 140–155 und „Im Zielbereich“ mit Zeit und Anteil wie im Cardio-Detail der App

#### Scenario: Lauf mit Puls, Schalter aus
- **GIVEN** derselbe Lauf
- **WHEN** Nutzer A ihn ohne Puls teilt
- **THEN** enthält die Momentaufnahme keinen bpm-Wert und die Seite weder Pulskarte noch Pulsspalte

### Requirement: Teilen aus dem Cardio-Detail

Das Detail einer Cardio-Einheit mit Strecke oder Distanz SHALL in der Werkzeugleiste die Taste „Teilen“ zeigen, sonst MUST sie fehlen. Sie öffnet das Teilen-Sheet mit Art „Cardio“, Sportart und Datum, der festen Zeile der Inhalte, mit Strecke dem Hinweis „Start und Ziel sind auf der Strecke immer auf 200 m verdeckt.“, den Schaltern „Puls“ (nur mit Pulsdaten, aus) und „Notizen“ (aus), ohne „Körpergewicht“ und „Mahlzeiten“. „Geteilte Links“ nennt die Art „Cardio“.

#### Scenario: Lauf mit Puls teilen
- **GIVEN** ein Lauf mit Strecke und Pulsreihe
- **WHEN** der Nutzer im Cardio-Detail „Teilen“ tippt
- **THEN** zeigt das Sheet den Hinweis zum Verdecken, „Puls“ und „Notizen“ ausgeschaltet, und „Link erstellen“ sendet `kind = cardio` mit `includeHeartRate = false`

#### Scenario: Einheit ohne Strecke und ohne Distanz
- **GIVEN** eine Einheit auf dem Crosstrainer ohne Distanz
- **WHEN** der Nutzer ihr Detail öffnet
- **THEN** fehlt die Taste „Teilen“

#### Scenario: Einheit noch nicht beim Server
- **GIVEN** der Server antwortet beim Anlegen mit 404 `share_link_not_found`
- **WHEN** der Nutzer „Link erstellen“ für eine Cardio-Einheit tippt
- **THEN** zeigt das Sheet „Die Einheit oder ihre Strecke ist noch nicht beim Server. Bitte gleich noch einmal versuchen.“

### Requirement: Geschätzte Energie nur mit Körpergewicht

Zeigt eine Seite kein Körpergewicht (Schalter aus, bei Cardio immer), MUST ihre Momentaufnahme bei Training, Tag, Woche und Cardio nur gemessene oder eingetragene Energie (Methoden `watch`, `imported`, `manual`) enthalten. Jede andere Methode gilt als Schätzung (heute `power`, `heartRate`, `speed`, `met`) und MUST fehlen, weil sie linear vom Körpergewicht abhängt. Eine Energiesumme, die eine ausgeblendete Schätzung enthielte, MUST ganz fehlen. In „Einheiten“ steht dann „ausgeblendet“.

#### Scenario: Krafttraining mit Schätzung ohne Körpergewicht
- **GIVEN** ein Krafttraining mit 295 kcal, Methode `met`
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder 295 kcal noch die Methode, und die Kachel „Energie“ fehlt

#### Scenario: Krafttraining mit Schätzung und Körpergewicht
- **GIVEN** dasselbe Training
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Cardio mit Schätzung
- **GIVEN** ein Lauf mit 410 kcal, Methode `speed`, und ein zweiter Lauf mit 820 kcal, Methode `watch`
- **WHEN** Nutzer A beide teilt
- **THEN** enthält die Momentaufnahme des ersten keine Energie, und die Seite des zweiten zeigt „820 kcal“ mit „Energie, Apple Watch“

#### Scenario: Woche mit gemischten Methoden
- **GIVEN** eine Woche mit einem Lauf mit 420 kcal von der Apple Watch und einem Krafttraining mit 310 kcal, Methode `met`
- **WHEN** Nutzer A die Woche ohne Körpergewicht teilt
- **THEN** zeigt „Einheiten“ beim Lauf „420 kcal · Apple Watch“ und beim Krafttraining „ausgeblendet“, die Momentaufnahme enthält 310 kcal nicht, und die Seite zeigt keine Energiesumme

### Requirement: Hinweis auf ausgeblendete geschätzte Energie

Fehlt auf einer Seite geschätzte Energie wegen des Körpergewichts, MUST der Fuß „geschätzte Energie“ unter „Ausgeblendet“ nennen, direkt nach „Körpergewicht“, bei Cardio nach „Notizen“. Fehlt keine, MUST der Eintrag fehlen. Das Teilen-Sheet von Training und Tag SHALL unter dem Schalter „Körpergewicht“ „Ohne Körpergewicht fehlt auch geschätzte Energie.“ zeigen. Die feste Zeile im Sheet einer Cardio-Einheit MUST „Energie“ nur bei gemessener oder eingetragener Energie nennen.

#### Scenario: Fuß eines Trainings mit ausgeblendeter Schätzung
- **GIVEN** ein Krafttraining mit 295 kcal, Methode `met`
- **WHEN** Nutzer A es ohne Körpergewicht und ohne Notizen teilt und die Seite aufgerufen wird
- **THEN** nennt der Fuß „Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie“

#### Scenario: Fuß ohne ausgeblendete Schätzung
- **GIVEN** ein Krafttraining mit 412 kcal von der Apple Watch
- **WHEN** Nutzer A es ohne Körpergewicht teilt
- **THEN** nennt der Fuß „geschätzte Energie“ nicht

#### Scenario: Hinweis im Teilen-Sheet
- **WHEN** der Nutzer das Teilen-Sheet eines beendeten Trainings öffnet
- **THEN** steht unter dem Schalter „Körpergewicht“ „Ohne Körpergewicht fehlt auch geschätzte Energie.“

#### Scenario: Cardio-Sheet mit geschätzter Energie
- **GIVEN** ein Lauf mit Strecke und 410 kcal, Methode `speed`
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** nennt die feste Zeile „Energie“ nicht

### Requirement: Makroziele nur mit Körpergewicht

Zeigt eine Seite kein Körpergewicht, MUST ihre Momentaufnahme bei Tag, Woche und Monat für jeden Tag nur das kcal-Ziel enthalten, auch bei einem von Hand gesetzten Ziel, weil Eiweiß-, Kohlenhydrat- und Fettziel eines berechneten Ziels vom Körpergewicht abhängen und ein im Editor geändertes berechnetes Ziel sie behalten kann. Gegessene Kalorien und Makros SHALL bleiben.

#### Scenario: Berechnetes Ziel im Gewichtszweig des Fettziels
- **GIVEN** ein Tag mit einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß, 158 g Kohlenhydraten und 72 g Fett, also 0,8 g Fett je kg bei 90 kg und mehr als 0,25 · 2.000 kcal / 9 kcal je g ≈ 56 g
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme das kcal-Ziel 2.000, aber kein Eiweiß-, Kohlenhydrat- oder Fettziel, und das Tagesziel der Seite lautet „2.000 kcal“ ohne Makros

#### Scenario: Berechnetes Ziel mit Körpergewicht
- **GIVEN** derselbe Tag
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** lautet das Tagesziel der Seite „2.000 kcal · Eiweiß 180 g · Kohlenhydrate 158 g · Fett 72 g“

#### Scenario: Von Hand gesetztes Ziel
- **GIVEN** ein Tag mit einem von Hand gesetzten Ziel von 2.500 kcal mit 160 g Eiweiß
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme das kcal-Ziel 2.500, aber kein Eiweißziel

### Requirement: Makroziele im Zeitraum

Bei Woche und Monat SHALL jeder Tag seinem eigenen Ziel folgen. Hat ein erfasster Tag ein ausgeblendetes Makroziel, MUST das mittlere Ziel nur kcal enthalten, und „Kurz erklärt“ MUST kein Eiweiß- oder Fettziel nennen. „Eiweiß erreicht“ (Überschrift, Tag für Tag, Tage unter 90 % in „Kurz erklärt“) MUST nur Tage mit sichtbarem Eiweißziel zählen. „Makros je Tag“ MUST den Strich am Ziel nur an Tagen mit sichtbarem Makroziel zeigen.

#### Scenario: Woche mit gemischten Zielen
- **GIVEN** eine Woche mit zwei erfassten Tagen: Montag mit einem von Hand gesetzten Ziel von 2.500 kcal mit 160 g Eiweiß, Dienstag mit einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß
- **WHEN** Nutzer A die Woche ohne Körpergewicht teilt
- **THEN** enthalten Montag und Dienstag nur ihr kcal-Ziel, das mittlere Ziel nur 2.250 kcal, „Kurz erklärt“ nennt kein Eiweißziel, und „Makros je Tag“ zeigt keinen Strich am Ziel

#### Scenario: Monat mit berechnetem Ziel
- **GIVEN** ein Monat, dessen erfasste Tage ein berechnetes Ziel von 2.000 kcal mit 180 g Eiweiß haben
- **WHEN** Nutzer A den Monat ohne Körpergewicht teilt
- **THEN** nennt „Ernährung im Schnitt“ das mittlere Ziel 2.000 kcal und kein Eiweißziel

### Requirement: Hinweis auf ausgeblendete Makroziele

Fehlen auf einer Seite Makroziele wegen des Körpergewichts, MUST der Fuß „Makroziele“ unter „Ausgeblendet“ nennen, nach „Körpergewicht“ und gegebenenfalls „geschätzte Energie“. Fehlen keine, MUST der Eintrag fehlen. Die Karte „Makros“ eines Tages mit Einträgen SHALL dann „Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.“ zeigen.

#### Scenario: Fuß eines Tages mit berechnetem Ziel
- **GIVEN** ein Tag mit einem berechneten Ziel
- **WHEN** Nutzer A ihn ohne Körpergewicht und ohne Notizen teilt und die Seite aufgerufen wird
- **THEN** nennt der Fuß „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Karte „Makros“ zeigt „Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.“

#### Scenario: Fuß eines Tages mit von Hand gesetztem Ziel
- **GIVEN** ein Tag mit einem von Hand gesetzten Ziel
- **WHEN** Nutzer A ihn ohne Körpergewicht teilt
- **THEN** nennt der Fuß „Makroziele“

### Requirement: Zeit- und Streckensätze auf geteilten Seiten

Geteilte Trainings SHALL Sätze auf Zeit und Strecke mit Gewicht, Metern und Dauer zeigen; geteilte Trainings und Wochen benennen Rekorde für längste Zeit, weiteste Strecke und höchstes Gewicht. Die Übungsliste eines Monats zeigt 1RM und zählt deshalb nur Sätze in Wiederholungen. Vorher erstellte Momentaufnahmen MUST unverändert lesbar bleiben.

#### Scenario: Geteilter Farmer's Walk
- **GIVEN** ein geteiltes Training mit Farmer's Walk, 32 kg über 40 m
- **WHEN** jemand den Link öffnet
- **THEN** zeigt der Satz „32 kg · 40 m“ und keine Wiederholungen

#### Scenario: Monat mit Unterarmstütz
- **GIVEN** ein Monat mit Bankdrücken und einem Training, das nur Unterarmstütz auf Zeit enthält
- **WHEN** der Nutzer den Monat teilt
- **THEN** entsteht der Link, und die Übungsliste nennt nur Bankdrücken

### Requirement: Körpergewicht bei gemischten Messarten

Ohne freigegebenes Körpergewicht MUST eine geteilte Seite Rekorde für Gewicht, 1RM und Volumen einer Übung weglassen, sobald einer ihrer berücksichtigten Blöcke in Wiederholungen einen Körpergewichtsanteil hat. Blöcke auf Zeit oder Strecke derselben Übung SHALL daran nichts ändern, gleich in welcher Reihenfolge sie stehen.

#### Scenario: Übung mit gewechseltem Typ
- **GIVEN** eine eigene Übung lief letzte Woche auf Zeit und diese Woche als reines Körpergewicht mit neuem Rekord
- **WHEN** der Nutzer die Woche ohne Körpergewicht teilt
- **THEN** nennt die Seite nur den Rekord an Wiederholungen
