## MODIFIED Requirements

### Requirement: Intervall-Vorlagen

Der Nutzer SHALL Vorlagen aus Phasen mit Dauer und Zielbereich (Zone oder bpm) wählen, anlegen, ändern und löschen können. Eigene Vorlagen MUST auf allen Geräten des Kontos und über MCP gleich sein; mitgelieferte bleiben fest in der App. Während einer Einheit mit Vorlage MUST der Zielbereich zu Phasenbeginn wechseln, und der Wechsel MUST angekündigt werden, auch bei gesperrtem Display.

#### Scenario: 4×4
- **GIVEN** Maximalpuls 190 und die Vorlage „4×4 (Norwegisch)“
- **WHEN** nach 10 min Aufwärmen die erste Belastungsphase beginnt
- **THEN** gilt Ziel 152–171 bpm und es erscheint „Phase 2/9 · Belastung 4:00 – Ziel 152–171“

#### Scenario: Karenz pro Phase
- **GIVEN** eine Belastungsphase beginnt mit Puls 140 bei Ziel 152–171
- **WHEN** der Puls innerhalb von 15 s auf 155 steigt
- **THEN** erscheint kein Alarm „Puls zu niedrig“

#### Scenario: Zonenvorlage ohne Zonen
- **GIVEN** keine Maximalpuls- oder Altersangabe
- **WHEN** der Nutzer „4×4 (Norwegisch)“ wählt
- **THEN** ist „Starten“ deaktiviert mit Verweis auf die Cardio-Einstellungen

#### Scenario: Vorlage zu Ende
- **GIVEN** die letzte Phase ist abgelaufen
- **WHEN** der Nutzer weiterfährt
- **THEN** läuft die Einheit weiter ohne Zielbereich, bis er beendet

#### Scenario: Vorlage auf zweitem Gerät
- **GIVEN** der Nutzer legt auf Gerät A die Vorlage „Schwelle 3×10“ an und ändert danach die Dauer der zweiten Phase
- **WHEN** Gerät B synchronisiert
- **THEN** zeigt Gerät B „Schwelle 3×10“ mit der geänderten Phase in „Eigene“ und im Start-Sheet
- **AND** nach dem Löschen auf Gerät A und dem nächsten Sync fehlt sie auf Gerät B

#### Scenario: Vom Assistenten angelegt
- **GIVEN** der Assistent hat über MCP die Vorlage „4×4 Rad“ angelegt
- **WHEN** das Telefon synchronisiert
- **THEN** steht „4×4 Rad“ unten in „Eigene“ und ist im Start-Sheet wählbar

## ADDED Requirements

### Requirement: Intervall-Vorlagen im Sync

Jede eigene Vorlage MUST eine kontogebundene Ressource `CardioTemplate` mit GUID sein: Name 1–100 Zeichen nach Trim (nicht eindeutig), 1–30 Phasen mit Name 1–60 Zeichen nach Trim, Dauer 30–3600 s, zusammen höchstens 14 400 s, Ziel `none`, `zone` 1–5 oder `bpm` 40–230 mit unten < oben. Höchstens 50 je Konto beim Anlegen. Ungültiges und die Grenze MUST `validation_failed` ergeben. Löschen entfernt die Vorlage; gespeicherte Einheiten bleiben. Mitgelieferte Vorlagen MUST nie synchronisiert werden.

#### Scenario: Grenzen gleich auf App und Server
- **GIVEN** die Fälle der Fixture `contracts/fixtures/cardio-templates.json`, etwa Name mit 101 Zeichen, Phase mit 29 s, 31 Phasen, Summe 14 401 s, Zone 6, 39–120 bpm oder Zieltyp `pace`
- **WHEN** App und Server sie prüfen
- **THEN** lehnen beide genau die ungültigen Fälle ab, und der Server antwortet auf eine solche Mutation mit 422 `validation_failed` und Feldfehlern

#### Scenario: 51. Vorlage
- **GIVEN** Nutzer A hat 50 eigene Vorlagen auf dem Server
- **WHEN** eine Mutation eine 51. anlegt
- **THEN** antwortet der Server mit `validation_failed`, eine Änderung einer der 50 gelingt, und nach einem Löschen gelingt das Anlegen

#### Scenario: Wiederholte Mutation
- **GIVEN** das Telefon hat offline „Schwelle 3×10“ angelegt
- **WHEN** es online die Mutation sendet und sie nach einer Zeitüberschreitung mit derselben Mutation-ID wiederholt
- **THEN** gibt es die Vorlage einmal in Version 1

#### Scenario: Fremde Vorlage
- **GIVEN** Nutzer B hat die Vorlage mit ID X
- **WHEN** Nutzer A eine Änderung oder Löschung von X sendet
- **THEN** antwortet der Server wie bei einer unbekannten ID, und die Vorlage von Nutzer B bleibt unverändert

#### Scenario: Reihenfolge
- **GIVEN** Nutzer A hat „B-Programm“ vor „A-Programm“ angelegt, beide sind auf dem Server, und eine dritte Vorlage wartet noch in der Outbox
- **WHEN** die App die Liste „Eigene“ zeigt
- **THEN** stehen „B-Programm“, „A-Programm“ und danach die wartende Vorlage

#### Scenario: Einheit bleibt nach Löschen der Vorlage
- **GIVEN** eine Einheit wurde mit „Schwelle 3×10“ aufgezeichnet
- **WHEN** der Nutzer die Vorlage ändert oder löscht
- **THEN** behält die Einheit Vorlagenname und Phasen

#### Scenario: Mitgelieferte Vorlage
- **GIVEN** die App zeigt „4×4 (Norwegisch)“ unter „Mitgeliefert“
- **WHEN** der Nutzer sie lange drückt
- **THEN** bietet die App nur „Duplizieren“ an, und die Outbox enthält keine Mutation für sie

### Requirement: Übernahme der Gerätevorlagen

Die App MUST die bisher nur auf dem Gerät gespeicherten eigenen Vorlagen einmal je Konto und Gerät nach dem ersten vollständigen Pull mit Protokoll 18 in ihrer Reihenfolge als `CardioTemplate` übernehmen und `lastTemplateId` umschreiben. Eine inhaltsgleiche Vorlage (Name nach Trim ohne Groß-/Kleinschreibung gleich, Phasen identisch) MUST NOT verdoppelt werden. Bis zur Übernahme MUST der alte Gerätespeicher unverändert gelten. Die Übernahme MUST nichts verwerfen.

#### Scenario: Online übernommen
- **GIVEN** ein Gerät hat drei alte Vorlagen „A“, „B“, „C“ und zuletzt „B“ genutzt
- **WHEN** der erste Pull mit Protokoll 18 abgeschlossen ist
- **THEN** stehen „A“, „B“, „C“ in dieser Reihenfolge als synchronisierte Vorlagen in „Eigene“, `cardioPreferences` enthält keinen Schlüssel `templates` mehr, und das Start-Sheet wählt „B“ vor

#### Scenario: Erster Start offline
- **GIVEN** das Gerät startet nach dem Update ohne Netz
- **WHEN** der Nutzer eine alte Vorlage ändert und danach das Wochenziel ändert
- **THEN** bleiben alle alten Vorlagen samt Änderung nutzbar, und nach dem ersten Pull werden sie übernommen

#### Scenario: Inhaltsgleich auf zwei Geräten
- **GIVEN** Gerät A hat „Schwelle“ schon übernommen, und Gerät B hat eine alte Vorlage „schwelle “ mit denselben Phasen und eine „Schwelle“ mit anderen Phasen
- **WHEN** Gerät B übernimmt
- **THEN** gibt es genau zwei Vorlagen „Schwelle“, und eine auf „schwelle “ zeigende `lastTemplateId` zeigt auf die von Gerät A

#### Scenario: Abbruch und neuer Lauf
- **GIVEN** die Übernahme brach nach der zweiten von drei Vorlagen ab
- **WHEN** sie erneut läuft
- **THEN** gibt es jede der drei Vorlagen genau einmal

#### Scenario: Kontowechsel
- **GIVEN** Konto A hat alte Vorlagen auf dem Gerät, Konto B nicht
- **WHEN** sich Konto B auf dem Gerät anmeldet und synchronisiert
- **THEN** hat Konto B keine Vorlagen von Konto A

#### Scenario: Gerät ist nicht Schreibgerät
- **GIVEN** das Gerät mit alten Vorlagen ist nicht Schreibgerät
- **WHEN** der erste Pull abgeschlossen ist
- **THEN** zeigt es die übernommenen Vorlagen sofort, und ihre Einträge warten in der Outbox, bis es Schreibgerät ist

#### Scenario: Zusammen mehr als 50
- **GIVEN** der Server hat 48 Vorlagen, und das Gerät übernimmt 5 weitere
- **WHEN** das Gerät synchronisiert
- **THEN** nimmt der Server zwei an, die übrigen drei stehen als abgelehnt in der Konfliktliste und bleiben lokal erhalten, bis der Nutzer sie verwirft
