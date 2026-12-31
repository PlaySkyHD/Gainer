# reminders Specification

## Purpose

Lokale Erinnerungen an Training, Check-in, Wochenrückschau und Jahresrückblick: Einstellungen je Gerät und Konto, offene Anlässe, Planung und Aufräumen. Das Öffnen beim Antippen regelt `ios-app`.

## Requirements

### Requirement: Erinnerungen einschalten

Unter „Mehr › Erinnerungen“ SHALL der Nutzer Erinnerungen an Training, Check-in, Wochenrückschau und Jahresrückblick mit Uhrzeit schalten können. Nur der Jahresrückblick ist anfangs an. Die iOS-Erlaubnis MUST erst beim ersten Einschalten gefragt werden; vorher stehen alle auf aus. Die Einstellungen MUST nur auf diesem Gerät je Konto liegen. Ohne Erlaubnis SHALL die Seite den Weg in die iOS-Einstellungen zeigen.

#### Scenario: Erste Erinnerung einschalten
- **GIVEN** iOS wurde noch nicht gefragt, alle Schalter stehen auf aus, und „Mehr“ zeigt „Aus“
- **WHEN** der Nutzer „Check-in“ einschaltet und zustimmt
- **THEN** ist der Schalter an, darunter steht „Uhrzeit“ mit 08:00, „Jahresrückblick“ ist ebenfalls an, und „Mehr“ zeigt zwei aktive Erinnerungen

#### Scenario: Erlaubnis fehlt
- **GIVEN** Mitteilungen sind für Gainer abgelehnt oder wurden später entzogen
- **WHEN** der Nutzer die Seite öffnet oder eine Erinnerung einschalten will
- **THEN** steht oben der Hinweis mit „iOS-Einstellungen öffnen“, eine ausgeschaltete Erinnerung bleibt aus und eine frühere Wahl bleibt erhalten

#### Scenario: Training ohne feste Tage
- **GIVEN** der Rhythmus ist eine Reihenfolge oder es gibt keinen
- **WHEN** der Nutzer die Seite öffnet
- **THEN** ist „Training“ gesperrt und nennt den Grund; eine frühere Wahl bleibt gespeichert und wirkt nach einem Wechsel zu festen Tagen wieder

#### Scenario: Speichern scheitert
- **GIVEN** die Einstellung lässt sich nicht speichern
- **WHEN** der Nutzer einen Schalter umlegt
- **THEN** springt der Schalter zurück und die Seite zeigt eine Fehlermeldung

### Requirement: Nur bei offenem Anlass erinnern

Eine Erinnerung SHALL nur kommen, wenn an dem Tag ein geplantes Training offen ist, der Check-in fehlt, montags eine ungesehene Wochenrückschau mit Daten oder im Januar ein offener Jahresrückblick vorliegt. Ist der Anlass erledigt, MUST die App geplante und zugestellte Erinnerungen dazu entfernen. Texte DÜRFEN höchstens Plannamen oder Jahr nennen, keine Messwerte. Geplant wird höchstens 14 Tage im Voraus.

#### Scenario: Check-in erledigt
- **GIVEN** die Erinnerung an den Check-in ist an und für heute geplant oder schon zugestellt
- **WHEN** der Nutzer den Check-in von heute mit Gewicht sichert
- **THEN** verschwindet die Erinnerung von heute und die von morgen bleibt

#### Scenario: Training verschoben, übersprungen oder begonnen
- **GIVEN** die Erinnerung an das Training ist an und heute ist „Beine“ geplant
- **WHEN** der Nutzer das Training beginnt, beendet, überspringt oder auf morgen verschiebt
- **THEN** kommt heute keine Erinnerung; nach dem Verschieben ist eine für morgen geplant

#### Scenario: Ortszeit bleibt
- **GIVEN** eine Erinnerung um 17:00
- **WHEN** die Uhr umgestellt wird oder der Nutzer in eine andere Zeitzone reist
- **THEN** kommt sie um 17:00 Ortszeit

#### Scenario: Wiederholtes Planen
- **GIVEN** alle vier Erinnerungen sind an
- **WHEN** die App mehrmals neu plant oder ein Planen nach einem Fehler wiederholt
- **THEN** gibt es höchstens 30 Erinnerungen und keine doppelt

#### Scenario: Check-in vom Server übernommen
- **GIVEN** die Erinnerung an den Check-in ist an, für heute geplant, und die Seite „Sync & Gerät“ ist offen
- **WHEN** der Sync nach „Lokalen Stand erzwingen“ den Check-in von heute mit Gewicht übernimmt
- **THEN** plant die App neu, und die Erinnerung von heute verschwindet

### Requirement: Mitteilung zum Jahresrückblick

Ist der Rückblick auf das Vorjahr mit mindestens 5 Trainingstagen noch nicht geöffnet und nicht ausgeblendet, SHALL „Dein <Jahr> ist fertig“ am 1. Januar zur eingestellten Uhrzeit kommen, anfangs 11:00. War bis dahin keine geplant, MUST die App sie im Januar zur nächsten eingestellten Uhrzeit nachholen. Je Jahr DARF höchstens eine fällig werden. Öffnen oder Ausblenden MUST sie entfernen.

#### Scenario: Zum Jahreswechsel
- **GIVEN** iOS erlaubt Mitteilungen, die Einstellungen sind unverändert, und das Jahr hat 5 Trainingstage
- **WHEN** der Nutzer die App am 19. Dezember öffnet
- **THEN** ist die Mitteilung für den 1. Januar um 11:00 geplant; mit 4 Trainingstagen fehlt sie

#### Scenario: Erst im Januar geöffnet
- **GIVEN** seit Dezember war die App nicht offen
- **WHEN** der Nutzer sie am 5. Januar um 12:00 öffnet, den Rückblick aber nicht
- **THEN** kommt die Mitteilung am 6. Januar um 11:00; im Februar käme keine mehr

#### Scenario: Schon gekommen
- **GIVEN** die Mitteilung war am 1. Januar um 11:00 fällig, und der Rückblick ist nicht geöffnet
- **WHEN** der Nutzer die Uhrzeit auf 20:00 ändert oder die Erinnerung aus- und einschaltet
- **THEN** kommt in diesem Jahr keine zweite

#### Scenario: Rückblick geöffnet oder ausgeblendet
- **GIVEN** die Mitteilung ist geplant oder zugestellt
- **WHEN** der Nutzer den Rückblick auf einem beliebigen Weg öffnet oder die Karte mit × ausblendet
- **THEN** verschwindet sie, und es kommt keine weitere

#### Scenario: Ohne Erlaubnis
- **GIVEN** iOS erlaubt Gainer keine Mitteilungen
- **WHEN** der 1. Januar kommt
- **THEN** erscheint keine Mitteilung, und die App fragt nicht nach; wird die Erlaubnis im Januar erteilt, holt die App sie nach

### Requirement: Erinnerungen gehören dem Konto

Beim Abmelden, Kontowechsel oder Löschen des Kontos MUST die App alle Erinnerungen des Kontos entfernen. Verspätete Planungen des alten Kontos MUST wirkungslos bleiben.

#### Scenario: Kontowechsel während des Planens
- **GIVEN** Konto A plant gerade Erinnerungen
- **WHEN** sich A abmeldet und Konto B anmeldet
- **THEN** bleibt keine Erinnerung von A, und ein verspäteter Aufruf von A ändert die Erinnerungen von B nicht

#### Scenario: Sitzung endete außerhalb der App
- **GIVEN** für ein inzwischen gesperrtes Konto sind Erinnerungen geplant
- **WHEN** die App startet und kein Konto öffnet
- **THEN** entfernt sie alle Erinnerungen

### Requirement: Keine Trainingserinnerung in der Pause

An Pausentagen MUST NOT eine Erinnerung ans Training kommen. Trägt der Nutzer eine Pause ein, ändert oder löscht er sie, MUST die App neu planen. Die Erinnerungen an Check-in und Wochenrückschau bleiben, wie sie eingestellt sind.

#### Scenario: Pause eingetragen
- **GIVEN** die Erinnerung ans Training ist an und für heute und Mittwoch geplant
- **WHEN** der Nutzer eine Pause von heute bis Sonntag einträgt
- **THEN** verschwinden beide, und die Erinnerung an den Check-in von morgen bleibt
