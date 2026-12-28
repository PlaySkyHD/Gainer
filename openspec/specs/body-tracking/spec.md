# body-tracking Specification

## Purpose
Körperziel, synchronisierte persönliche Daten (Geburtsdatum, Größe, Geschlecht, Herzfrequenzen, Gewichtseinheit) und tägliche Check-ins mit Gewicht, Schlaf und Schritten, verbunden mit Apple Health: Werte vorausfüllen und zurückschreiben, Gewicht prüfen und importieren, abgeschlossene Workouts exportieren.

## Requirements

### Requirement: Körperziel verwalten

Das System SHALL ein Körperziel mit Zielart, positivem Startgewicht, positivem Zielgewicht, Startdatum und optionalem Zieldatum speichern. Die Zielart MUST `Bulk`, `Maintain` oder `Cut` sein. Nach dem Sichern eines Körperziels SHALL die App „Kalorienziel berechnen?“ mit „Berechnen“ und „Später“ anbieten; bei aktivem Körperziel zeigt dessen Karte die Zeile „Kalorienziel berechnen“.

#### Scenario: Gültiges Ziel anlegen

- **GIVEN** ein authentifizierter Nutzer besitzt kein aktives Körperziel
- **WHEN** er eine gültige Zielart, Start- und Zielgewicht sowie ein gültiges Startdatum übermittelt
- **THEN** wird das Ziel diesem Nutzer zugeordnet und als aktiv gespeichert

#### Scenario: Ungültiges Ziel ablehnen

- **GIVEN** die Zielart ist unbekannt, ein Gewicht ist nicht positiv oder endlich oder das Zieldatum liegt vor dem Startdatum
- **WHEN** das Ziel gespeichert werden soll
- **THEN** wird die gesamte Änderung mit feldbezogenen Fehlern abgelehnt und kein Ziel gespeichert

#### Scenario: Kalorienziel nach dem Sichern anbieten

- **GIVEN** der Nutzer sichert ein neues oder geändertes Körperziel in der App
- **WHEN** das Sheet des Körperziels schließt
- **THEN** fragt ein Sheet „Kalorienziel berechnen?“; „Berechnen“ öffnet den Bedarfsrechner, „Später“ schließt ohne Änderung

#### Scenario: Zeile nur mit aktivem Körperziel

- **GIVEN** der Nutzer hat kein aktives Körperziel
- **WHEN** er den Check-in-Tab öffnet
- **THEN** gibt es die Zeile „Kalorienziel berechnen“ nicht

### Requirement: Genau ein aktives Ziel und erhaltene Zielhistorie

Das System MUST pro Nutzer höchstens ein aktives Körperziel führen und SHALL vergangene Ziele mit ihren ursprünglichen Zielwerten und Zeitangaben erhalten.

#### Scenario: Neues Ziel ersetzt das aktive Ziel

- **GIVEN** ein Nutzer besitzt bereits ein aktives Ziel
- **WHEN** er ein neues gültiges Ziel aktiviert
- **THEN** wird das bisherige Ziel beendet und in der Historie erhalten, während ausschließlich das neue Ziel aktiv ist

#### Scenario: Zielhistorie abrufen

- **GIVEN** ein Nutzer besitzt ein aktives und mehrere vergangene Ziele
- **WHEN** er seine Ziele abruft
- **THEN** erhält er genau ein als aktiv gekennzeichnetes Ziel und ausschließlich seine unverändert erhaltenen vergangenen Ziele

### Requirement: Täglichen Check-in erfassen

Das System SHALL je Check-in einen lokalen Kalendertag, ein positives endliches Körpergewicht und Erstellungszeitpunkt speichern. Es SHALL optional Schritte, Schlafdauer (0 bis 24 Stunden), Ruhepuls, HRV, Körperfett (2 bis 70 %) und fettfreie Masse (größer 0, unter dem Gewicht, in kg) akzeptieren, die beiden letzten mit zwei Nachkommastellen. Kalorien und Makros früherer Check-ins SHALL der Server weiter annehmen; die App erfasst sie dort nicht mehr.

#### Scenario: Check-in nur mit Pflichtwerten

- **GIVEN** ein authentifizierter Nutzer hat für den gewählten Kalendertag noch keinen Check-in
- **WHEN** er ein gültiges Körpergewicht übermittelt
- **THEN** wird ein Check-in für diesen Nutzer und Kalendertag mit einem Erstellungszeitpunkt gespeichert

#### Scenario: Check-in mit optionalen Tageswerten

- **GIVEN** ein Nutzer übermittelt neben dem Gewicht gültige Schritt- und Schlafwerte
- **WHEN** der Check-in gespeichert wird
- **THEN** werden genau die übermittelten optionalen Werte gemeinsam mit Gewicht, Kalendertag und Zeitstempel gespeichert

#### Scenario: Ungültige Check-in-Werte

- **GIVEN** das Gewicht fehlt oder ein numerischer Wert ist nicht endlich, negativ oder außerhalb seiner definierten Grenze
- **WHEN** der Check-in gespeichert werden soll
- **THEN** wird die gesamte Änderung mit feldbezogenen Fehlern abgelehnt und kein Teilwert gespeichert

#### Scenario: Check-in mit Körperzusammensetzung

- **GIVEN** ein Nutzer übermittelt 80 kg Gewicht, 15 % Körperfett und 68 kg fettfreie Masse
- **WHEN** der Check-in gespeichert wird
- **THEN** werden beide Werte mit zwei Nachkommastellen gespeichert und synchronisiert; ein Check-in mit nur einem oder keinem der beiden Werte ist ebenfalls gültig

#### Scenario: Ungültige Körperzusammensetzung

- **GIVEN** das Gewicht ist 80 kg
- **WHEN** Körperfett 1,9 oder 70,1 oder eine fettfreie Masse von 80 kg oder mehr übermittelt wird
- **THEN** lehnen App und Server die gesamte Änderung mit einem Fehler am jeweiligen Feld ab

#### Scenario: Beide Messwerte nicht ineinander umrechenbar

- **GIVEN** Gewicht 80 kg, Körperfett 15 % und fettfreie Masse 60 kg
- **WHEN** der Check-in gespeichert wird
- **THEN** werden beide Messwerte unverändert gespeichert, ohne stille gegenseitige Korrektur

#### Scenario: Weglassen erhält die Werte

- **GIVEN** ein gespeicherter Check-in mit Körperfett und fettfreier Masse
- **WHEN** ein Hintergrund-Update die Felder nicht übergibt
- **THEN** bleiben Körperfett und fettfreie Masse erhalten

#### Scenario: Ausdrückliches Leeren löscht die Werte

- **GIVEN** ein gespeicherter Check-in mit Körperfett und fettfreier Masse
- **WHEN** der Nutzer die Felder im Formular bewusst leert
- **THEN** speichert die App sie als leer

### Requirement: Ein Check-in pro Nutzer und Kalendertag

Das System MUST je Nutzer und lokalem Kalendertag höchstens einen täglichen Check-in speichern und MUST parallele oder wiederholte Neuanlagen eines zweiten Check-ins verhindern.

#### Scenario: Doppelten Check-in ablehnen

- **GIVEN** für einen Nutzer existiert bereits ein Check-in am gewählten Kalendertag
- **WHEN** er einen weiteren Check-in mit einer anderen ID für denselben Tag anlegt
- **THEN** antwortet die API mit `409 Conflict` und der vorhandene Check-in bleibt unverändert

#### Scenario: Gleicher Kalendertag bei verschiedenen Nutzern

- **GIVEN** Nutzer A besitzt bereits einen Check-in für einen Kalendertag
- **WHEN** Nutzer B für denselben Kalendertag seinen ersten Check-in anlegt
- **THEN** wird der Check-in für Nutzer B unabhängig gespeichert

### Requirement: Eigenen Check-in korrigieren

Das System SHALL einem Nutzer erlauben, Werte seines bestehenden Check-ins zu korrigieren, ohne für denselben Nutzer und Tag einen zusätzlichen Datensatz anzulegen. Eine erfolgreiche Korrektur MUST den Änderungszeitpunkt aktualisieren und den Erstellungszeitpunkt erhalten.

#### Scenario: Gültige Korrektur speichern

- **GIVEN** ein Nutzer besitzt einen Check-in mit stabiler ID
- **WHEN** er dessen Gewicht oder optionale Tageswerte durch gültige Werte ersetzt
- **THEN** wird derselbe Datensatz vollständig aktualisiert und kein zweiter Check-in erzeugt

#### Scenario: Ungültige Korrektur verwerfen

- **GIVEN** ein vorhandener Check-in enthält gültige Werte
- **WHEN** der Nutzer eine Korrektur mit ungültigen Werten sendet
- **THEN** bleibt der zuvor gespeicherte Check-in vollständig unverändert

### Requirement: Isolation von Zielen und Check-ins

Das System MUST Ziele und Check-ins anhand des authentifizierten Nutzers lesen und verändern und SHALL fremde Ressourcen wie nicht vorhandene Ressourcen behandeln.

#### Scenario: Fremdes Ziel abrufen

- **GIVEN** Nutzer A ist authentifiziert und kennt die ID eines Ziels von Nutzer B
- **WHEN** Nutzer A dieses Ziel abruft
- **THEN** antwortet die API mit `404 Not Found` und gibt keine Zieldaten zurück

#### Scenario: Fremden Check-in korrigieren

- **GIVEN** Nutzer A ist authentifiziert und kennt die ID eines Check-ins von Nutzer B
- **WHEN** Nutzer A eine Korrektur sendet
- **THEN** antwortet die API mit `404 Not Found` und der Check-in von Nutzer B bleibt unverändert

### Requirement: Schlanker Check-in

Der Check-in SHALL nur Datum, Gewicht, Körperfett, fettfreie Masse, Schlaf und Schritte zeigen. Oben stehen die Datums-Chips „Heute“, „Gestern“ und „Anderer Tag“, darunter das Gewicht mit einer Waagen-Skala ohne Differenzzahl, dann die Kacheln Schlaf und Schritte. Körperfett und fettfreie Masse SHALL unter „Weitere Messwerte“ stehen, eingeklappt, solange beide leer sind. Berechnete Werte MUST NOT gespeichert werden. Kalorien und Makros MUST NOT eingegeben werden; alte Werte bleiben erhalten.

#### Scenario: Neuer Check-in
- **GIVEN** der Nutzer öffnet einen neuen Check-in
- **WHEN** das Sheet erscheint
- **THEN** ist der Chip „Heute“ gewählt, darunter stehen das Gewichtsfeld mit Waagen-Skala, die Kacheln Schlaf und Schritte und eingeklappte „Weitere Messwerte“, ohne Pflichthinweis und ohne Felder für Kalorien oder Makros

#### Scenario: Abgeleitete fettfreie Masse
- **GIVEN** ein Check-in mit 80 kg und 15 % Körperfett ohne fettfreie Masse
- **WHEN** der Nutzer „Heute“ ansieht
- **THEN** zeigt die App „Fettfreie Masse 68 kg (berechnet)“ (FFM = Gewicht × (1 − KF/100), bzw. KF = 100 × (1 − FFM/Gewicht) für den umgekehrten Fall) und speichert den Wert nicht

#### Scenario: Verlauf und Kalender zeigen Körperfett
- **GIVEN** ein Check-in mit 80 kg und gemessenem Körperfett von 15,2 %
- **WHEN** der Nutzer den Verlauf oder die Kalender-Tagesansicht öffnet
- **THEN** zeigt der Verlauf „80 kg · 15,2 % KF“ und die Tagesansicht beide Körperzusammensetzungs-Werte, sofern gesetzt

#### Scenario: Health-Vorbelegung von Körperfett und fettfreier Masse
- **GIVEN** Apple Health liefert für heute 15 % Körperfett und 68 kg fettfreie Masse und der Nutzer bearbeitet beide Felder noch nicht
- **WHEN** er das Check-in-Formular öffnet
- **THEN** sind „Weitere Messwerte“ offen und beide Felder mit der Health-Kennzeichnung vorbelegt
- **AND** gespeicherte Werte haben beim Bearbeiten Vorrang, und eine verspätete Health-Antwort überschreibt keine Eingabe und kein bewusstes Leeren
- **AND** ungültige Health-Proben oder eine fettfreie Masse ab dem Gewicht werden nicht vorbelegt

#### Scenario: Anderer Tag
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Anderer Tag“ und im aufgeklappten Kalender den 30. November tippt
- **THEN** klappt der Kalender zu, der Chip zeigt „Mo., 30. Nov.“ und das Formular zeigt den Check-in dieses Tages

#### Scenario: Waagen-Skala ohne Differenzzahl
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 82,4 eingibt
- **THEN** steht der Zeiger der Skala auf 82,4 und ein hohles Dreieck auf 82,5, ohne Differenzzahl und ohne eigene VoiceOver-Ansage
- **AND** bei einem Tippfehler wie 824 steht der Zeiger am Rand mit einem Pfeil

### Requirement: Gewicht aus und nach Apple Health

Das Gewicht SHALL mit dem jüngsten Apple-Health-Wert des Check-in-Tags vorausgefüllt werden und editierbar bleiben. Liegt für den Tag kein Health-Wert einer anderen Quelle vor, MUST das gespeicherte Gewicht nach Apple Health geschrieben werden, ohne bei erneutem Speichern Duplikate zu erzeugen. Messungen anderer Quellen SHALL die App ohne Bestätigung übernehmen, wie unter „Automatische Gewichtsübernahme aus Apple Health“ beschrieben.

#### Scenario: Vorausgefülltes Gewicht
- **GIVEN** Apple Health enthält für heute 81,4 kg
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** steht 81,4 im Gewichtsfeld mit dem Hinweis „aus Apple Health“

#### Scenario: Gewicht nach Health schreiben
- **GIVEN** Apple Health enthält für heute kein Gewicht
- **WHEN** der Nutzer 80,9 kg speichert und danach auf 81,0 kg korrigiert
- **THEN** enthält Apple Health genau eine Gainer-Probe mit 81,0 kg

### Requirement: Körperfett und fettfreie Masse nach Apple Health

Gespeichertes, gemessenes oder eingegebenes Körperfett und fettfreie Masse SHALL wie das Gewicht nach Apple Health geschrieben werden, wenn für den Tag kein Health-Wert einer anderen Quelle vorliegt, ohne bei erneutem Speichern Duplikate zu erzeugen. Berechnete Werte MUST NOT geschrieben werden. Fehlende Schreiberlaubnis oder Fehler MUST das Speichern des Check-ins nicht verhindern.

#### Scenario: Körperfett nach Health schreiben
- **GIVEN** Apple Health enthält für heute kein Körperfett
- **WHEN** der Nutzer 15 % speichert und danach auf 14,5 % korrigiert
- **THEN** enthält Apple Health genau eine Gainer-Probe mit 14,5 %

#### Scenario: Fremde Probe und berechneter Wert
- **GIVEN** Apple Health enthält für heute eine Körperfett-Probe einer anderen Quelle
- **WHEN** der Nutzer den Check-in speichert, auch mit nur berechneter fettfreier Masse
- **THEN** schreibt die App weder das Körperfett noch den berechneten Wert nach Apple Health

### Requirement: Automatischer Abgleich von Körperfett und fettfreier Masse

Die App MUST Körperfett und fettfreie Masse aus Apple Health ohne Nutzeraktion in vorhandene Check-ins übernehmen: beim Laden von Kalender und Körper-Tab und bei der Rückkehr in die App für die letzten 90 Tage, nach dem Speichern eines Check-ins für dessen Tag. Je Tag gilt die jüngste Messung, auf zwei Stellen gerundet. Ein leeres Feld wird gefüllt; ein gespeicherter Wert SHALL nur ersetzt werden, wenn er selbst eine Health-Messung des Tages ist. Der Abgleich MUST NOT nach Berechtigungen fragen.

#### Scenario: Messung bei geschlossener App
- **GIVEN** ein Check-in von heute und die Waage schreibt 23,0 % Körperfett und 62,79 kg fettfreie Masse nach Apple Health, während Gainer geschlossen ist
- **WHEN** der Nutzer Gainer öffnet
- **THEN** zeigt der Check-in von heute beide Werte, ohne dass der Nutzer etwas tut

#### Scenario: Neuere Messung, Eingabe bleibt
- **GIVEN** ein Check-in mit eingegebenen 21 % Körperfett und fettfreier Masse 62,1 kg aus einer Messung um 7:02 Uhr
- **WHEN** die Waage um 11:06 Uhr 23,0 % und 62,79 kg schreibt und der Abgleich läuft, auch mehrmals
- **THEN** bleiben 21 % Körperfett, die fettfreie Masse wird 62,79 kg, und ein weiterer Abgleich ändert nichts

#### Scenario: Messung ohne Check-in
- **GIVEN** eine Messung von heute und noch kein Check-in
- **WHEN** der Nutzer den Check-in speichert
- **THEN** enthält der Check-in die Werte der Messung

### Requirement: Schlaf als Zu-Bett- und Aufstehzeit

Schlaf SHALL über „Zu Bett“ und „Aufgestanden“ erfasst und als Dauer in Minuten gespeichert werden. Die Kachel „Schlaf“ zeigt die Dauer mit Herkunft (aus Apple Health, „ohne Uhrzeiten“ oder die Zeiten), ohne Schlaf „Eintragen“; ein Tipp klappt Zu Bett, Aufgestanden und Dauer auf. Leere Zeiten schlagen 23:00 bzw. 7:00 vor. Eine Schlafanalyse der vorangehenden Nacht MUST die Zeiten vorausfüllen. Ohne fremde Schlafdaten MUST manuell erfasster Schlaf nach Apple Health geschrieben werden.

#### Scenario: Schlaf aus Health
- **GIVEN** Apple Health enthält Schlaf von 23:10 bis 6:45
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** zeigt die Kachel „Schlaf“ „7 h 35 min“ mit „aus Apple Health“
- **AND** nach einem Tipp auf die Kachel stehen 23:10 und 6:45 in den Zeilen und die Dauer lautet „7 h 35 min“

#### Scenario: Schlaf über Mitternacht
- **GIVEN** der Nutzer wählt Zu Bett 23:30 und Aufgestanden 7:00
- **WHEN** er speichert
- **THEN** werden 450 Minuten gespeichert

#### Scenario: Gespeicherte Dauer ohne Zeiten
- **GIVEN** ein gespeicherter Check-in hat 438 Minuten Schlaf, aber keine eingetragenen Zeiten
- **WHEN** der Nutzer ihn bearbeitet
- **THEN** zeigt die Kachel „7 h 18 min“ mit „ohne Uhrzeiten“, aufgeklappt zeigen beide Zeiten „Eintragen“, und beim Sichern bleibt die Dauer erhalten

### Requirement: Schritte nur aus Apple Health

Schritte SHALL als Tagessumme aus Apple Health angezeigt und mit dem Check-in gespeichert werden. Zusätzlich MUST die App die Tagessummen aus Apple Health als Tagesaktivität speichern, auch an Tagen ohne Check-in. Eine manuelle Eingabe MUST NOT angeboten werden.

#### Scenario: Keine Schrittdaten
- **GIVEN** Apple Health liefert keine Schritte für den Tag
- **WHEN** der Check-in angezeigt wird
- **THEN** steht dort „Keine Daten aus Apple Health“ und Schritte bleiben leer

#### Scenario: Schritte ohne Gewicht
- **GIVEN** der Import ist freigegeben und Apple Health meldet für gestern 9.200 Schritte, es gibt keinen Check-in
- **WHEN** die App geöffnet wird
- **THEN** speichert sie für gestern 9.200 Schritte als Tagesaktivität und synchronisiert sie

### Requirement: Health-Fehler blockieren nicht

Fehlende Berechtigungen oder Fehler beim Lesen oder Schreiben von Apple Health MUST NOT das Speichern des Check-ins verhindern.

#### Scenario: Schreiben verweigert
- **GIVEN** der Nutzer hat das Schreiben nach Health abgelehnt
- **WHEN** er einen Check-in speichert
- **THEN** wird der Check-in gespeichert und es erscheint kein Fehler

### Requirement: Gewichtsimport mit Prüfung und Duplikatschutz

Die App MUST auf ausdrückliche Anfrage Gewichtsproben des gewählten Zeitraums mit Einheit, Messzeit und Quelle zur Auswahl anzeigen. Im Prüfbildschirm DARF erst ausdrückliche Bestätigung daraus Check-ins mit atomarer Outbox machen und bestehende Check-ins nicht still überschreiben. Dieselbe Health-Probe MUST pro Konto ohne Duplikat bleiben, auch mit der automatischen Übernahme. Vor Bestätigung MUST die App erklären, dass bestätigte Check-ins in den eigenen Gainer-Server-Sync gelangen.

#### Scenario: Messung prüfen und übernehmen
- **GIVEN** eine gültige Health-Gewichtsprobe und Konto A als aktives Schreibgerät
- **WHEN** A den Import prüft und bestätigt
- **THEN** wird ein eigener Check-in mit korrekt normalisierter Einheit/Datum und genau einer stabilen Mutation erzeugt

#### Scenario: Probe erneut importieren oder Konto wechseln
- **GIVEN** eine bereits importierte Probe von A oder ein bestehender Check-in am gleichen Tag
- **WHEN** im Prüfbildschirm ein erneuter Import oder ein Import unter Konto B angefragt wird
- **THEN** wird bei A kein Duplikat angelegt, ein fachlicher Tageskonflikt verlangt eine Entscheidung und eine Bestätigung unter A erzeugt keinen Check-in für B

#### Scenario: Review abbrechen
- **GIVEN** Health-Werte werden im Review angezeigt
- **WHEN** der Nutzer den Import abbricht
- **THEN** entstehen keine Gainer-Fachdaten und keine Servermutationen und temporäre Auswahlwerte werden verworfen

### Requirement: Expliziter idempotenter Workout-Export

Die App MUST nur eigene abgeschlossene Workouts nach Apple Health exportieren, nach Bestätigung oder per automatischem Sichern. Sie MUST Beginn, Ende und Trainingsart korrekt abbilden, unbekannte Energie-/Pulswerte weglassen und Wiederholungen über eine stabile Zuordnung ohne Duplikate behandeln. Health-Ausfall DARF Speichern oder Sync nicht zurückrollen; Abmelden DARF exportierte Einträge nicht pauschal löschen.

#### Scenario: Export verliert lokale Bestätigung
- **GIVEN** ein Workout wurde nach Health geschrieben, aber die App endet vor lokaler Bestätigung
- **WHEN** derselbe Export erneut angefordert wird
- **THEN** erkennt die App den bereits zugeordneten Export und erstellt kein zweites Workout

#### Scenario: Health-Schreibzugriff fehlt
- **GIVEN** ein abgeschlossenes Gainer-Workout ohne Health-Schreibzugriff
- **WHEN** der Nutzer exportieren möchte
- **THEN** zeigt die App einen fehlgeschlagenen oder nicht erlaubten Export mit Wiederholungsmöglichkeit und behält Workout, Historie und Sync unverändert

### Requirement: Gemeinsamer Health-Dialog im Check-in-Formular

Für das Check-in-Formular MUST das Öffnen oder der Wechsel des Check-in-Datums die gemeinsame Health-Anfrage für alle Typen der App auslösen, solange diese noch etwas fragen würde; danach fragt das Formular nicht erneut. Das Lesen der Übersicht MUST keine Berechtigungsanforderung auslösen. Das Ergebnis DARF NICHT als Zusage eines Lesezugriffs gewertet werden.

#### Scenario: Ein Systemdialog im Check-in-Formular
- **GIVEN** Apple Health ist auf dem Gerät verfügbar und Gainer hat noch nicht nach Apple Health gefragt
- **WHEN** der Nutzer ein Check-in-Formular öffnet oder im Formular das Datum wechselt
- **THEN** stellt die App genau eine Anforderung für alle Typen, die die iPhone-App liest und schreibt, darunter Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht, Körperfett, fettfreie Masse und Schlaf (schreiben)
- **AND** ein weiteres Öffnen oder ein weiterer Datumswechsel fragt nicht erneut

#### Scenario: Kein Berechtigungsdialog beim Lesen der Übersicht
- **GIVEN** der Nutzer hat noch kein Check-in-Formular geöffnet
- **WHEN** die Übersicht die Schritte für heute liest
- **THEN** erscheint kein Berechtigungsdialog

#### Scenario: Check-in-Formular ohne verfügbares Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet
- **THEN** fordert die App keine Berechtigung an und der Check-in bleibt manuell nutzbar

### Requirement: Gewicht in der Kontoeinheit

Gewichte im Körper-Tab, in der Gewichtskarte, im Kalender und in der Health-Prüfung SHALL in der Gewichtseinheit des Kontos (kg oder lbs) erscheinen, mit höchstens einer Nachkommastelle ohne überflüssige Null. Gespeichert wird weiterhin in kg. Der Check-in- und Ziel-Editor SHALL in der Kontoeinheit arbeiten; die Einheit wird nur unter „Persönliche Daten“ gewählt.

#### Scenario: Konto in lbs
- **GIVEN** die Kontoeinheit ist lbs und ein Check-in hat 80 kg
- **WHEN** der Nutzer den Körper-Tab öffnet
- **THEN** zeigen Heute-Zeile und Verlauf „176,4 lbs“ und nirgends „kg“

#### Scenario: Ganze Zahl
- **GIVEN** die Kontoeinheit ist kg und das Ziel ist 82 kg
- **WHEN** der Körper-Tab das Ziel zeigt
- **THEN** steht dort „82 kg“, nicht „82,0 kg“

### Requirement: Zieldatum und Verlauf direkt bedienbar

Ein gesetztes Zieldatum SHALL im Ziel-Editor über eine sichtbare rote Zeile „Zieldatum entfernen“ entfernbar sein. Ohne Zieldatum zeigt die Zeile „Optional“; ein Tipp klappt den Kalender mit der Schnellwahl „In 8 Wochen“, „In 12 Wochen“ und „In 16 Wochen“ im Editor auf, ohne zweites Sheet. Das Startdatum MUST vor einem gesetzten Zieldatum liegen. Zeilen im Verlauf SHALL den Check-in ihres Tages öffnen. Sichern SHALL mit Haptik und Ansage bestätigt, Fehler im Editor MUST angesagt werden.

#### Scenario: Zieldatum entfernen
- **GIVEN** der Ziel-Editor hat ein Zieldatum
- **WHEN** der Nutzer „Zieldatum entfernen“ tippt
- **THEN** zeigt die Zeile „Optional“ und nach „Sichern“ hat das Ziel kein Zieldatum

#### Scenario: Zieldatum per Schnellwahl
- **GIVEN** der Ziel-Editor ohne Zieldatum
- **WHEN** der Nutzer „Zieldatum“ und dann „In 8 Wochen“ tippt
- **THEN** steht das Datum in acht Wochen in der Zeile, die Zusammenfassung oben nennt „8 Wochen“ und es ist kein zweites Sheet offen

#### Scenario: Verlaufszeile antippen
- **GIVEN** der Verlauf zeigt einen Check-in von vor drei Tagen
- **WHEN** der Nutzer die Zeile antippt
- **THEN** öffnet sich der Check-in-Editor dieses Tages mit seinem Gewicht

#### Scenario: Check-in sichern
- **GIVEN** der Check-in-Editor mit gültigem Gewicht
- **WHEN** der Nutzer „Sichern“ tippt und das Speichern gelingt
- **THEN** schließt das Sheet, die Bestätigung „Check-in gesichert“ erscheint und das Gerät gibt eine leichte Haptik

### Requirement: Persönliche Daten

Jeder Nutzer SHALL höchstens ein synchronisiertes Profil mit Geburtsdatum, Größe (100 bis 250 cm, höchstens eine Nachkommastelle), Geschlecht für die Formeln (männlich oder weiblich), maximaler Herzfrequenz (100 bis 250 bpm), Ruhepuls (30 bis 120 bpm) und Gewichtseinheit (kg oder lb) haben. Jedes Feld MUST leer sein dürfen; ein Geburtsdatum MUST zwischen dem 01.01.1900 und heute in UTC+14 liegen. App und Server MUST Werte außerhalb der Grenzen ablehnen; die App prüft nur geänderte Felder.

#### Scenario: Anlegen, ändern und teilweise leeren
- **GIVEN** Nutzer A hat noch kein Profil
- **WHEN** er Größe 180,5 cm und Geschlecht weiblich speichert, danach die Größe auf 181 cm ändert und den Ruhepuls leert
- **THEN** hat das Profil 181 cm, weiblich und keinen Ruhepuls, die übrigen Felder sind unverändert
- **AND** sein zweites Gerät zeigt nach dem Sync dieselben Werte

#### Scenario: Ungültige Werte
- **WHEN** die App oder der Server eine Größe von 99 oder 251 cm, ein Geburtsdatum in der Zukunft, eine maximale Herzfrequenz von 99 oder 251 bpm oder einen Ruhepuls von 29 oder 121 bpm speichern soll
- **THEN** wird nichts gespeichert und das Feld als ungültig gemeldet

#### Scenario: Fehlende Pflichtangaben
- **GIVEN** das Profil hat nur die Größe
- **WHEN** die App die fehlenden Angaben für den Kalorienrechner bestimmt
- **THEN** sind es Geburtsdatum und Geschlecht

#### Scenario: Fehlende Pflichtangaben auf der Seite
- **GIVEN** das Profil hat nur die Größe 180,5 cm
- **WHEN** der Nutzer „Persönliche Daten“ öffnet
- **THEN** zeigt die Größe „180,5 cm“, Geburtsdatum und Geschlecht zeigen „Fehlt“ in Akzentfarbe

### Requirement: Persönliche Daten gezielt ändern und übernehmen

Das Profil SHALL als Sync-Ressource `UserProfile` unter einer je Konto festen ID laufen. Eine Änderung MUST genau die genannten Felder setzen, auch auf leer, und der Server MUST sich je Feld merken, dass es ausdrücklich gesetzt oder geleert wurde. Eine Übernahme von Werten, die bisher nur auf dem Gerät lagen, MUST nur Felder füllen, die leer und nie ausdrücklich gesetzt oder geleert wurden, und MUST nie einen Wert ersetzen.

#### Scenario: Bewusst geleert bleibt leer
- **GIVEN** Nutzer A hat den Ruhepuls im Profil geleert
- **WHEN** ein bisher offline gewesenes Gerät seine lokal gespeicherten Werte übernimmt, darunter einen Ruhepuls
- **THEN** bleibt der Ruhepuls leer, und nur leere, nie gesetzte Felder werden gefüllt

#### Scenario: Zwei Geräte übernehmen gleichzeitig
- **GIVEN** zwei Geräte von Nutzer A übernehmen unterschiedliche lokale Werte, beide ohne bekanntes Profil
- **WHEN** beide synchronisieren
- **THEN** behält das Profil die Werte des ersten Geräts, das zweite füllt nur noch leere Felder, und eine Wiederholung ändert nichts

#### Scenario: Änderung eines anderen Felds
- **GIVEN** das Profil ist leer
- **WHEN** der Nutzer nur die Größe speichert und danach ein Gerät Geschlecht und Größe übernimmt
- **THEN** bleibt die Größe des Nutzers, und das Geschlecht wird gefüllt

### Requirement: Persönliche Daten gehören dem Konto

Kein Nutzer DARF ein fremdes Profil lesen oder ändern. Account-Export und Kontolöschung MUST das Profil einschließen.

#### Scenario: Export und Löschung
- **GIVEN** Nutzer A und Nutzer B haben je ein Profil
- **WHEN** Nutzer A seine Daten exportiert und danach sein Konto gelöscht wird
- **THEN** enthält der Export sein Profil, nach der Löschung ist es entfernt und das Profil von Nutzer B unverändert

#### Scenario: Fremde Profil-ID
- **GIVEN** Nutzer A hat ein Profil
- **WHEN** Nutzer B eine Änderung mit der Profil-ID von A sendet
- **THEN** lehnt der Server ab, und das Profil von A bleibt unverändert

### Requirement: Seite Persönliche Daten

Die App SHALL alle Angaben über die Person auf der Seite „Persönliche Daten“ zeigen, erreichbar unter Mehr über die Konto-Karte und die Gruppe „Über dich“: Geburtsdatum mit Alter, Größe, Geschlecht, maximale Herzfrequenz (ohne Eintrag die Schätzung aus dem Alter), Ruhepuls und Gewichtseinheit. Jede Änderung MUST sofort im Profil gespeichert werden, offline lokal. Ziele und Geräte-Einstellungen MUST NOT auf der Seite stehen.

#### Scenario: Anzeige mit Alter
- **GIVEN** das Geburtsdatum ist der 14.03.1998, heute ist der 30.11.2026
- **WHEN** der Nutzer die Seite öffnet
- **THEN** steht beim Geburtsdatum „14.03.1998 · 28 Jahre“

#### Scenario: Schätzwert ohne Max-HF
- **GIVEN** der Nutzer ist 23 Jahre alt und hat keine maximale Herzfrequenz eingetragen
- **WHEN** er die Seite öffnet
- **THEN** steht bei der maximalen Herzfrequenz „geschätzt 192 bpm (aus dem Alter)“

#### Scenario: Erreichbar unter Mehr
- **GIVEN** dem Profil fehlen Pflichtangaben
- **WHEN** der Nutzer Mehr öffnet
- **THEN** zeigt die Zeile „Persönliche Daten“ in „Über dich“ einen roten Punkt und „Angaben fehlen“, und Zeile wie Konto-Karte öffnen die Seite

### Requirement: Hinweis bei fehlenden persönlichen Daten

Fehlen einem bestätigten Profilstand Pflichtangaben, SHALL die App die Seite einmal je Konto als Vollbild mit „Später“ öffnen, nie während Training, Cardio-Einheit oder eines anderen Vollbilds, dann beim nächsten Wechsel zur Übersicht. Danach MUST die Übersicht oben eine einzeilige Karte mit den fehlenden Feldern zeigen, solange dort nicht „Erste Schritte“ steht. Ein unbekannter Profilstand MUST keine fehlenden Angaben melden.

#### Scenario: Einmal nach der Anmeldung
- **GIVEN** ein Konto mit beendetem Training und leerem Profil, der Pull ist abgeschlossen
- **WHEN** die Übersicht erscheint und der Nutzer „Später“ tippt
- **THEN** öffnet sich die Seite genau einmal, und die Übersicht zeigt „Persönliche Daten fehlen: Geburtsdatum, Größe, Geschlecht“

#### Scenario: Training läuft
- **GIVEN** ein Training ist aktiv und Pflichtangaben fehlen
- **WHEN** die App startet
- **THEN** öffnet sich die Seite erst, wenn das Training endet und die Übersicht sichtbar ist

#### Scenario: Alles eingetragen
- **GIVEN** die Übersicht zeigt die Hinweiskarte
- **WHEN** der Nutzer das letzte fehlende Pflichtfeld speichert
- **THEN** verschwinden Karte und roter Punkt sofort

#### Scenario: Offline-Start ohne Profil
- **GIVEN** das Gerät startet offline und kennt noch keinen Profilstand
- **WHEN** die Übersicht erscheint
- **THEN** erscheinen weder Seite noch Karte

#### Scenario: Neues Konto
- **GIVEN** die Übersicht zeigt „Erste Schritte“ und Pflichtangaben fehlen
- **WHEN** der Nutzer × tippt
- **THEN** erscheint die einzeilige Karte, die vorher gefehlt hat

### Requirement: Übernahme lokaler persönlicher Daten

Die App SHALL lokal gespeicherte Max-HF, Ruhepuls und eine gewählte Einheit lbs einmal je Konto nur per Übernahme (`fillMissingOnly`) ins Profil schreiben, nie Standardwerte oder das Alter; das Alter MUST nur als Hinweis erscheinen. Abgeschlossen ist sie erst nach Verarbeitung durch den Server; bis dahin gelten die lokalen Werte als Rückfall, danach nicht mehr. Abbruch und Neustart MUST fortsetzen, ohne doppelte Übernahme.

#### Scenario: Werte erscheinen auf einem zweiten Gerät
- **GIVEN** lokal Max-HF 190, Ruhepuls 55 und Einheit lbs, das Profil ist leer
- **WHEN** das Gerät synchronisiert und danach ein zweites Gerät
- **THEN** zeigt das zweite Gerät 190 bpm, 55 bpm und lbs

#### Scenario: Profilwert hat Vorrang
- **GIVEN** das Profil hat schon Max-HF 180, lokal stehen 190
- **WHEN** die Übernahme läuft
- **THEN** bleibt 180

#### Scenario: Altes Alter
- **GIVEN** in Cardio war Alter 34 gespeichert, heute ist 2026
- **WHEN** der Nutzer die Seite öffnet und das Geburtsdatum wählt
- **THEN** steht „In Cardio war Alter 34 hinterlegt“, der Datumswähler startet beim 01.01.1992, und kein Geburtsdatum wird automatisch gesetzt

#### Scenario: Erster Start offline
- **GIVEN** lokal Max-HF 190 und keine Verbindung
- **WHEN** die App startet und später wieder online ist
- **THEN** wartet die Übernahme bis zur Serverbestätigung, Cardio nutzt bis dahin 190, und danach ist sie abgeschlossen

#### Scenario: Kontowechsel mit wartender Übernahme
- **GIVEN** die Übernahme von Konto A wartet auf den Server
- **WHEN** sich Konto B anmeldet
- **THEN** bleibt der Auftrag bei Konto A, und Konto B übernimmt keine Werte von A

### Requirement: Tagesaktivität aus Apple Health

Nach der gemeinsamen Health-Anfrage MUST die App bei Start und Rückkehr die Tagessummen von Schritten und aktiver Energie der letzten 35 lokalen Tage bis jetzt lesen und je Tag als `DailyActivityDay` speichern, nur wenn sich ein Wert geändert hat. Ein Tag ohne Probe MUST null bleiben, nie 0, und ein fehlender Wert DARF einen gespeicherten nicht löschen.

#### Scenario: Unveränderter Tag
- **GIVEN** gestern ist mit 9.200 Schritten gespeichert
- **WHEN** Apple Health beim nächsten Öffnen dieselben Werte meldet
- **THEN** speichert die App nichts neu

#### Scenario: Freigabe durch eine andere Health-Funktion
- **GIVEN** der Nutzer hat „Zugriff erlauben und übernehmen“ nie getippt, aber die gemeinsame Anfrage im Check-in-Formular beantwortet
- **WHEN** die App das nächste Mal startet oder zurückkehrt
- **THEN** liest sie Tagesaktivität und Workouts aus Apple Health ohne weitere Nutzeraktion

### Requirement: Tagesaktivität auf dem Server

Der Server MUST je Nutzer und Datum einen Tag mit ganzen Schritten (0–200.000) und aktiver Energie (0–20.000 kcal) halten, Basisversionen prüfen und Nutzer isolieren. Aktive Energie MUST nur über den eingeschalteten Aktivitätsausgleich (`nutrition-targets`) in Tagesziele einfließen, nie in Rechner oder Vorschläge; die Schritte zählen für den Aktivitätsvorschlag wie die eines Check-ins, je Tag der höhere Wert.

#### Scenario: Tag ohne Check-in zählt für den Vorschlag
- **GIVEN** 20 Tage Tagesaktivität mit Schritten und keine Check-ins im Fenster
- **WHEN** der Aktivitätsvorschlag berechnet wird
- **THEN** zählen 20 Schritttage und es gibt eine vorgeschlagene Alltagsstufe

#### Scenario: Aktive Energie nur mit Ausgleich im Ziel
- **GIVEN** Nutzer A hat für gestern 1.150 kcal aktive Energie und den Aktivitätsausgleich aus, Nutzer B hat eigene Tage mit Ausgleich an
- **WHEN** der Server das Ziel von heute für Nutzer A bestimmt
- **THEN** ist es das Ziel der Tagesart ohne Ausgleich, und die Tage von B fließen nicht ein

### Requirement: Ein Check-in je Datum in der App
Liegen für ein Datum lokal mehrere Check-in-Zeilen vor, etwa weil ein Pull einen nie bestätigten lokalen Check-in nicht übernehmen konnte, MUST die App im Verlauf genau einen Check-in dieses Datums zeigen und Änderungen an genau diese Zeile schreiben. Eine vom Server bestätigte Zeile MUST dabei vor einer unbestätigten gelten.

#### Scenario: Bestätigte Zeile gewinnt
- **GIVEN** für den 12.10. liegen ein unbestätigter lokaler Check-in und ein vom Server bestätigter Check-in vor
- **WHEN** der Nutzer den Verlauf öffnet oder den Check-in des Tages ändert, Schritte, Ruhewerte oder Körperzusammensetzung übernommen werden
- **THEN** zeigt der Verlauf den 12.10. einmal mit den Werten der bestätigten Zeile, und die Änderung geht als Update mit deren Serverversion an die bestätigte Zeile

### Requirement: Gewichtsfeld sofort tippbereit

Ein neuer Check-in ohne Gewicht aus Apple Health SHALL nach der Antwort von Health das Gewichtsfeld fokussieren und die Zahlentastatur öffnen; beim Bearbeiten, nach einem Datumswechsel, einer Berührung des Sheets und unter VoiceOver nicht. Das Gewicht ist eine 64-pt-Anzeige, leer mit dem jüngsten Check-in der letzten 30 Tage als Platzhalter („82,5“); die Kopfzeile nennt ihn mit Tag. „Gewicht ist erforderlich.“ MUST erst nach einem Speicherversuch erscheinen und bei einer Eingabe verschwinden.

#### Scenario: Gewicht sofort tippbereit
- **GIVEN** Apple Health liefert für heute kein Gewicht, der Check-in von gestern hatte 82,5 kg
- **WHEN** der Nutzer morgens einen neuen Check-in öffnet
- **THEN** hat das Gewichtsfeld den Fokus, die Zahlentastatur ist offen, das Feld zeigt den Platzhalter „82,5“ und die Kopfzeile „zuletzt 82,5 kg · gestern“

#### Scenario: Speichern ohne Gewicht
- **GIVEN** ein neuer Check-in ohne Gewicht
- **WHEN** der Nutzer „Sichern“ tippt
- **THEN** erscheint „Gewicht ist erforderlich.“ am Gewicht und verschwindet, sobald er ein Gewicht eingibt

### Requirement: Erklärung und Aktualität im Check-in

Die fettfreie Masse SHALL eine einzeilige Erklärung tragen („Fettfreie Masse: alles außer Fett, nicht die Muskelmasse der Waage.“). Nach einem Sync SHALL der sichtbare Check-in-Tab Gewichtskarte und Verlauf neu laden, ein verdeckter beim nächsten Anzeigen.

#### Scenario: Sync während der Check-in-Tab offen ist
- **GIVEN** der Check-in-Tab ist sichtbar und ein Sync bringt einen neueren Check-in
- **WHEN** der Sync endet
- **THEN** zeigen Gewichtskarte und Verlauf den neuen Check-in, ohne dass der Nutzer den Tab wechselt

### Requirement: Rückfrage bei Ausreißern

Weicht ein Gewicht um mehr als 10 % vom Platzhalter-Vorwert ab, MUST „Sichern“ nicht speichern, sondern unter der Waagen-Skala „Deutlich anders als zuletzt (82,5 kg)“ in Warnfarbe mit Warnsymbol zeigen und ansagen. Führt eine Kommaverschiebung (÷ 10 oder × 10) auf höchstens 10 % an den Vorwert, SHALL „82,4 kg meinen?“ den Wert nur ins Feld übernehmen; „824 kg ist richtig“ bestätigt und sichert. Beide sind tonale Tasten. Ein weiteres „Sichern“ MUST den Hinweis mit Warn-Haptik erneut ansagen.

#### Scenario: Ausreißer bestätigen
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 824 eingibt und zweimal „Sichern“ tippt
- **THEN** ist nichts gespeichert, und am Feld stehen „Deutlich anders als zuletzt (82,5 kg)“, „82,4 kg meinen?“ und „824 kg ist richtig“

#### Scenario: Ausreißer ausdrücklich übernehmen
- **GIVEN** am Feld steht der Hinweis zu 824 kg mit „824 kg ist richtig“
- **WHEN** der Nutzer „824 kg ist richtig“ tippt
- **THEN** speichert die App 824 kg

#### Scenario: Kommaverschiebung übernehmen
- **GIVEN** am Feld steht der Hinweis zu 824 kg mit „82,4 kg meinen?“
- **WHEN** der Nutzer „82,4 kg meinen?“ tippt
- **THEN** steht 82,4 im Feld, der Hinweis ist weg und es ist noch nichts gespeichert

#### Scenario: Keine passende Kommaverschiebung
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 28,2 eingibt und „Sichern“ tippt
- **THEN** erscheint nur „28,2 kg ist richtig“ ohne Vorschlag, weil weder 2,82 noch 282 in die Nähe von 82,5 kg führen

#### Scenario: Änderung hebt den Hinweis auf
- **GIVEN** am Feld steht der Hinweis zu 824 kg
- **WHEN** der Nutzer den Wert im Feld ändert
- **THEN** verschwindet der Hinweis

### Requirement: Körperziel-Editor mit Zusammenfassung

Der Ziel-Editor SHALL für Aufbau und Abnehmen oben „84 → 78 kg“ mit der Differenz („−6 kg“), mit Zieldatum den Zeitraum in Wochen und aus dem Ziel-Fortschritt des Entwurfs den Rest („noch 4,4 kg“) und die nötige Rate zeigen; keine Prognose. Die Zielarten MUST überall gleich heißen: „Aufbau“, „Halten“, „Abnehmen“ (Editor, Karte im Check-in-Tab und Verlauf). Der Editor hat keine eigene Einheitenwahl; Gewichte stehen in der Kontoeinheit aus „Persönliche Daten“.

#### Scenario: Ziel anlegen
- **GIVEN** der Nutzer öffnet das Körperziel, wählt „Abnehmen“ und gibt 84 kg Start- und 78 kg Zielgewicht ein
- **WHEN** er „In 12 Wochen“ als Zieldatum wählt
- **THEN** zeigt die Zusammenfassung „84 → 78 kg“, „−6 kg“ und „12 Wochen“

#### Scenario: Gleiche Namen
- **GIVEN** ein aktives Ziel der Art `Cut`
- **WHEN** der Nutzer den Check-in-Tab und den Editor öffnet
- **THEN** heißt die Zielart an beiden Stellen „Abnehmen“

#### Scenario: Rest und nötige Rate
- **GIVEN** das aktuelle Gewicht ist 82,4 kg, und der Entwurf lautet Abnehmen 84 → 78 kg mit Zieldatum
- **WHEN** der Editor die Zusammenfassung zeigt
- **THEN** stehen darunter zusätzlich „noch 4,4 kg“ und die nötige Rate je Woche; bei „Halten“, unpassender Richtung oder ohne Gewicht in 30 Tagen entfallen beide

### Requirement: Halten-Ziel im Editor

Für „Halten“ SHALL der Editor oben nur „Halten bei 82,4 kg“ zeigen, ohne Pfeil und Differenz, und nur das gehaltene Gewicht („Halten bei“) abfragen; es wird als Start- und Zielgewicht gesichert. Ein geöffnetes Halten-Ziel mit unverändertem Haltegewicht MUST sein gespeichertes Startgewicht behalten. Die Karte im Check-in-Tab und der Verlauf SHALL ein Halten-Ziel als „Halten · 82,4 kg“ ohne Pfeil zeigen.

#### Scenario: Wechsel zu Halten
- **GIVEN** ein aktives Ziel Abnehmen 84 → 78 kg und ein Check-in von gestern mit 82,4 kg
- **WHEN** der Nutzer im Editor „Halten“ wählt
- **THEN** zeigt die Zusammenfassung „Halten bei 82,4 kg“ ohne „−6 kg“, und das Formular zeigt nur die Zeile „Halten bei“ mit 82,4 kg und „Gewicht von gestern übernommen“

#### Scenario: Zurück zu Abnehmen
- **GIVEN** der Editor zeigt nach dem Wechsel von Abnehmen 84 → 78 kg „Halten bei 82,4 kg“
- **WHEN** der Nutzer wieder „Abnehmen“ wählt
- **THEN** zeigt die Zusammenfassung wieder „84 → 78 kg“

#### Scenario: Halten-Ziel unverändert sichern
- **GIVEN** ein gespeichertes Halten-Ziel mit 83 kg Start- und 82 kg Zielgewicht
- **WHEN** der Nutzer es öffnet und ohne Änderung des Haltegewichts sichert
- **THEN** bleibt das Startgewicht 83 kg

#### Scenario: Halten auf der Karte
- **GIVEN** ein aktives Halten-Ziel bei 82,4 kg
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** zeigt die Karte „Halten · 82,4 kg“ ohne Pfeil

### Requirement: Hinweis bei unpassender Zielrichtung

Liegt bei „Aufbau“ das Ziel nicht über bzw. bei „Abnehmen“ nicht unter dem Start, SHALL die Zusammenfassung statt der Differenz einen Hinweis in Warnfarbe zeigen: „Aufbau braucht ein Ziel über dem Start“, „Abnehmen braucht ein Ziel unter dem Start“ oder bei gleichem Gewicht „Ziel gleich Start: dafür „Halten“ wählen“. „Sichern“ MUST möglich bleiben, weil Server, App und MCP die Richtung nicht prüfen.

#### Scenario: Abnehmen mit höherem Ziel
- **GIVEN** Abnehmen mit Start 84 kg
- **WHEN** der Nutzer 86 kg als Ziel eingibt
- **THEN** steht statt der Differenz „Abnehmen braucht ein Ziel unter dem Start“ in Warnfarbe, und „Sichern“ bleibt aktiv

#### Scenario: Ziel gleich Start
- **GIVEN** Aufbau mit Start 80 kg
- **WHEN** der Nutzer 80 kg als Ziel eingibt
- **THEN** steht statt der Differenz „Ziel gleich Start: dafür „Halten“ wählen“ in Warnfarbe

### Requirement: Startgewicht aus dem letzten Check-in

Ohne aktives Ziel SHALL der Editor das Gewicht eines Check-ins, der jünger als 7 Tage ist, vorbelegen: beim ersten Ziel, das bei „Halten“ beginnt, als gehaltenes Gewicht, nach einem Wechsel zu Aufbau oder Abnehmen als Startgewicht. Nach einem Wechsel der Zielart bietet die Aktionszeile „Ab heute mit 82,4 kg starten“ am Ende der Gewichtsgruppe an, Startdatum und Startgewicht neu zu setzen. Sie ändert nichts ohne Tipp und entfernt ein Zieldatum, das danach nicht mehr nach dem Start läge.

#### Scenario: Startgewicht aus dem Check-in
- **GIVEN** der Nutzer hat kein aktives Ziel und vor drei Tagen 84 kg eingetragen
- **WHEN** er das Körperziel öffnet und „Abnehmen“ wählt
- **THEN** ist das Startgewicht mit 84 kg vorbelegt

#### Scenario: Erstes Ziel beginnt bei Halten
- **GIVEN** der Nutzer hat kein aktives Ziel und vor drei Tagen 84 kg eingetragen
- **WHEN** er das Körperziel öffnet
- **THEN** ist „Halten“ gewählt und „Halten bei“ mit 84 kg vorbelegt

#### Scenario: Neue Phase ab heute
- **GIVEN** ein aktives Ziel „Aufbau“ seit März und ein Check-in von heute mit 82,4 kg
- **WHEN** der Nutzer die Zielart auf „Abnehmen“ wechselt und in der Gruppe „Gewicht“ „Ab heute mit 82,4 kg starten“ tippt
- **THEN** sind Startdatum heute und Startgewicht 82,4 kg gesetzt

#### Scenario: Halten ab heute
- **GIVEN** ein aktives Ziel „Abnehmen“ seit März und ein Check-in von heute mit 82,4 kg
- **WHEN** der Nutzer die Zielart auf „Halten“ wechselt und „Ab heute mit 82,4 kg starten“ tippt
- **THEN** sind Startdatum heute sowie Startgewicht und gehaltenes Gewicht 82,4 kg gesetzt

### Requirement: Check-in eintragen als Hauptaktion

Der Check-in-Tab SHALL ganz oben den Zustand von heute zeigen, erst darunter den Verlauf. Ohne Check-in von heute: Panel „Heute noch nicht gewogen“, „zuletzt 82,5 kg · gestern“ und Signaltaste „Check-in eintragen“; ein heute gemessener Ruhewert steht darunter als „wartet auf Check-in“. Mit Check-in MUST die Signaltaste entfallen: Das Gewichtspanel trägt als Kopfzeile „Heute erfasst“ mit Haken-Quadrat und tonaler Taste „Bearbeiten“, das Gewicht steht nur einmal. Das „+“ oben bleibt.

#### Scenario: Morgens ohne Check-in
- **GIVEN** der letzte Check-in ist von gestern mit 82,5 kg
- **WHEN** der Nutzer morgens den Check-in-Tab öffnet
- **THEN** steht ganz oben „Heute noch nicht gewogen“ mit „zuletzt 82,5 kg · gestern“ und der Signaltaste „Check-in eintragen“ als erstem bedienbarem Element des Inhalts, und „+“ steht in der Kopfzeile

#### Scenario: Nach dem heutigen Check-in
- **GIVEN** oben steht „Heute noch nicht gewogen“
- **WHEN** der Nutzer den heutigen Check-in mit 82,4 kg sichert
- **THEN** entfällt die Signaltaste und das Panel darüber, das Gewichtspanel zeigt oben „Heute erfasst“ mit „Bearbeiten“, darunter 82,4 kg ein einziges Mal, und „Heute“ darunter zeigt Schritte und Schlaf

#### Scenario: Wartender Ruhewert
- **GIVEN** heute wurde vor dem Check-in Ruhepuls und HRV gemessen
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter dem Panel „Ruhepuls und HRV“ mit „wartet auf Check-in“

#### Scenario: VoiceOver nach dem Check-in
- **GIVEN** der Check-in von heute mit 82,4 kg ist gesichert
- **WHEN** VoiceOver das Gewichtspanel liest
- **THEN** hört der Nutzer „Heute erfasst, 82,4 Kilogramm“ und danach die Taste „Bearbeiten“, das Gewicht aber nicht noch einmal

### Requirement: Ziel-Fortschritt

Mit aktivem Körperziel SHALL die App den Ziel-Fortschritt nach `body-goal-progress-v1` genau wie der Server rechnen (`contracts/fixtures/body-goal-progress.json`) und zeigen: Rest zum Ziel, geschafften Anteil als Nebenskala ohne Signal, Bewertung mit Symbol und Wort und darunter den „Trend seit Zielbeginn“, mit Zieldatum auch die nötige Rate. Er steht im Check-in unter „Körperziel“ und im Gewichtspanel der Übersicht, in der Kontoeinheit. VoiceOver MUST ihn als ein Element lesen.

#### Scenario: Gleiche Rechnung wie der Server
- **GIVEN** ein beliebiger Fall der gemeinsamen Fixture
- **WHEN** die App den Fortschritt für dessen Ziel, Gewichte und Tag rechnet
- **THEN** stimmen Status, aktuelles Gewicht und Datum, Rest, Abstand, Anteil, Trend, nötige Rate und Messpunkte mit dem erwarteten Ergebnis überein

#### Scenario: Auf Kurs mit Zieldatum
- **GIVEN** Abnehmen 84 → 78 kg ab 1. Oktober bis 1. Februar und Check-ins alle vier Tage bis 82,4 kg heute
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter „Körperziel“ „noch 4,4 kg bis 78 kg“, „26 % geschafft“, ein Häkchen mit „auf Kurs“ und „Trend seit Zielbeginn −0,29 kg/Woche · nötig −0,51 kg/Woche“

#### Scenario: Zu langsam ohne Zieldatum
- **GIVEN** Abnehmen ohne Zieldatum mit einem Trend von −0,02 kg je Woche
- **WHEN** der Fortschritt erscheint
- **THEN** steht ein Warndreieck mit „kaum Bewegung“ und „Trend seit Zielbeginn −0,02 kg/Woche“

#### Scenario: Ziel erreicht
- **GIVEN** das aktuelle Gewicht liegt unter dem Zielgewicht von 78 kg
- **WHEN** der Fortschritt erscheint
- **THEN** steht „Ziel 78 kg erreicht“ mit voller Skala ohne Signal, „100 % geschafft“ und Haken-Quadrat mit „Ziel erreicht“

#### Scenario: Halten
- **GIVEN** Halten bei 82 kg, aktuell 82,4 kg und stabil
- **WHEN** der Fortschritt erscheint
- **THEN** steht „0,4 kg über 82 kg“ mit Häkchen und „stabil“, ohne Skala und ohne Anteil

#### Scenario: Zu wenig Messungen
- **GIVEN** seit Zielbeginn gibt es zwei Messungen
- **WHEN** der Fortschritt erscheint
- **THEN** stehen Rest und Anteil, „zu wenig Messungen“ ohne Symbol und „Bewertung ab 3 Messungen seit Zielbeginn“

#### Scenario: Kein Gewicht in 30 Tagen
- **GIVEN** die letzte Messung ist älter als 30 Tage
- **WHEN** der Fortschritt erscheint
- **THEN** steht nur „Kein Gewicht in den letzten 30 Tagen“

#### Scenario: VoiceOver und Kontoeinheit
- **GIVEN** die Kontoeinheit ist lbs und das Ziel ist auf Kurs
- **WHEN** VoiceOver den Fortschritt liest
- **THEN** hört der Nutzer ein Element „Körperziel: noch 9,7 Pfund bis 172 Pfund, 26 Prozent geschafft, auf Kurs“

#### Scenario: Einheit bricht nicht allein um
- **GIVEN** die Textgröße ist 200 % und das Ziel ist auf Kurs
- **WHEN** „noch 4,4 kg bis 78 kg“ über zwei Zeilen läuft
- **THEN** stehen „4,4 kg“, „78 kg“ und „26 % geschafft“ jeweils mit ihrer Einheit in einer Zeile

### Requirement: Koffein-Einstellungen im Profil

Das Profil SHALL optional die Halbwertszeit (1,5 bis 10 h in 0,5-h-Schritten), die Schlafenszeit (Uhrzeit in ganzen Minuten) und die Toleranz (0 bis 200 mg in 5-mg-Schritten) speichern; leer MUST als 5 h, 23:00 und 30 mg wirken. Die Felder MUST wie die übrigen Profilfelder einzeln synchronisiert werden. App und Server MUST Werte außerhalb der Grenzen oder Schritte ablehnen.

#### Scenario: Einstellen und synchronisieren
- **GIVEN** Nutzer A hat keine Koffein-Einstellungen
- **WHEN** er die Halbwertszeit auf 6,5 h und die Schlafenszeit auf 22:30 setzt
- **THEN** sind diese Werte auch auf seinem zweiten Gerät und über MCP wirksam, die Toleranz bleibt 30 mg

#### Scenario: Ungültige Werte
- **WHEN** die App oder der Server eine Halbwertszeit von 1 h, 10,5 h oder 5,2 h oder eine Toleranz von 205 mg oder 12 mg speichern soll
- **THEN** wird nichts gespeichert und das Feld als ungültig gemeldet

#### Scenario: Ältere App
- **GIVEN** das Profil hat eine Halbwertszeit von 7 h
- **WHEN** eine App ohne Koffein-Einstellungen die Größe ändert
- **THEN** bleibt die Halbwertszeit 7 h

### Requirement: Koffein-Einstellungen bedienen

Die App SHALL die drei Einstellungen in einer Gruppe „Koffein“ auf „Persönliche Daten“ zeigen, mit dem wirksamen Wert und dem Hinweis auf den Standard, und aus dem Koffein-Sheet über „Einstellungen“ erreichbar machen. Jede Änderung MUST sofort im Profil gespeichert werden.

#### Scenario: Aus dem Sheet
- **GIVEN** das Koffein-Sheet ist offen
- **WHEN** der Nutzer „Einstellungen“ wählt und die Toleranz auf 50 mg setzt
- **THEN** zeigt das Sheet danach die Toleranzlinie bei 50 mg

### Requirement: Halbwertszeit schätzen

Die App SHALL im Sheet „Halbwertszeit“ eine Taste „Schätzen“ anbieten, die mit den Fragen Rauchen und Pille (Ja/Nein, ohne Vorauswahl) eine Halbwertszeit schätzt: 5 h × 0,65 bei Rauchen × 1,5 bei Pille, auf 0,5 h gerundet (x,25 und x,75 aufwärts), begrenzt auf 1,5–10 h. Das Ergebnis MUST immer mit dem Hinweis erscheinen, dass es eine Schätzung ohne medizinische Aussage ist; die Quellen MUST erreichbar sein.

#### Scenario: Vier Fälle
- **WHEN** der Nutzer nein/nein, nur Rauchen, nur Pille oder beides wählt
- **THEN** zeigt das Sheet 5, 3,5, 7,5 bzw. 5 Stunden mit dem Hinweis

### Requirement: Geschätzte Halbwertszeit übernehmen

„Übernehmen“ im Assistenten SHALL erst mit beiden Antworten aktiv sein und nur die Halbwertszeit wie eine manuelle Änderung speichern. Die Antworten MUST NOT gespeichert oder gesendet werden; „Abbrechen“ und Wischen MUST nichts ändern.

#### Scenario: Übernehmen erst mit beiden Antworten
- **GIVEN** nur die Frage zum Rauchen ist beantwortet
- **THEN** zeigt das Sheet kein Ergebnis und „Übernehmen“ ist deaktiviert

#### Scenario: Übernehmen speichert nur die Halbwertszeit
- **GIVEN** die gespeicherte Halbwertszeit ist 5 h
- **WHEN** der Nutzer Rauchen „Ja“, Pille „Nein“ wählt und „Übernehmen“ tippt
- **THEN** zeigt der −/+-Wert 3,5 h, das Profil speichert und synchronisiert nur die Halbwertszeit 3,5 h, und beim erneuten Öffnen des Assistenten sind beide Fragen unbeantwortet

#### Scenario: Gleicher Wert
- **GIVEN** die wirksame Halbwertszeit ist 5 h
- **WHEN** der Nutzer nein/nein wählt und „Übernehmen“ tippt
- **THEN** schließt das Sheet, ohne das Profil zu ändern

#### Scenario: Abbrechen
- **WHEN** der Nutzer nach beiden Antworten „Abbrechen“ tippt oder das Sheet wegwischt
- **THEN** bleiben Profil und −/+-Wert unverändert

### Requirement: Automatische Gewichtsübernahme aus Apple Health

Die App MUST beim Öffnen und bei jeder Rückkehr Gewichtsmessungen der letzten 90 Tage einschließlich heute übernehmen, ein Lauf zur Zeit; Kalender und Körper-Tab starten nur einen, wenn in dieser Phase noch keiner las. Je Tag gilt die jüngste Messung fremder Quellen; eigene Gainer-Proben MUST NOT übernommen werden. Ein Tag ohne Check-in erhält einen nur mit Gewicht. Ein gespeichertes Gewicht SHALL nur ersetzt werden, wenn es selbst ein Health-Wert des Tages ist. Jede Probe zählt je Konto einmal.

#### Scenario: Waagenwert ohne Check-in
- **GIVEN** die Waage schreibt heute 80,4 kg nach Apple Health, es gibt noch keinen Check-in von heute, und der Gewichts-Lesezugriff wurde schon einmal angefragt
- **WHEN** der Nutzer Gainer öffnet
- **THEN** gibt es einen Check-in von heute mit 80,4 kg, der synchronisiert wird

#### Scenario: Eigene Gainer-Probe
- **GIVEN** Apple Health enthält für einen Tag ohne Check-in nur eine von Gainer geschriebene Gewichtsprobe
- **WHEN** die automatische Übernahme läuft
- **THEN** entsteht kein Check-in

#### Scenario: Eingabe bleibt
- **GIVEN** ein Check-in von heute mit eingegebenen 82,0 kg und eine fremde Messung von heute mit 80,4 kg
- **WHEN** die automatische Übernahme läuft
- **THEN** bleibt das Gewicht 82,0 kg

#### Scenario: Neuere Messung ersetzt übernommenes Gewicht
- **GIVEN** ein Check-in von heute mit 80,4 kg, übernommen aus einer Messung um 7:00 Uhr
- **WHEN** die Waage um 9:00 Uhr 80,1 kg schreibt und die Übernahme läuft
- **THEN** zeigt der Check-in 80,1 kg

#### Scenario: Jüngste Messung und Zeitraum
- **GIVEN** heute eine Messung um 7:00 Uhr mit 80,6 kg und um 8:00 Uhr mit 80,2 kg sowie eine Messung vor 90 Tagen
- **WHEN** die automatische Übernahme läuft
- **THEN** hat der Check-in von heute 80,2 kg und für den Tag vor 90 Tagen entsteht kein Check-in

#### Scenario: Wiederholte und gleichzeitige Läufe
- **GIVEN** eine fremde Messung wurde bereits übernommen
- **WHEN** die Übernahme erneut läuft oder zwei Auslöser gleichzeitig kommen
- **THEN** entsteht keine zweite Übernahme derselben Probe und Apple Health wird je Lauf nur einmal gelesen

#### Scenario: Kein erneutes Lesen nach jedem Sync
- **GIVEN** die Übernahme hat in dieser Vordergrundphase Apple Health gelesen
- **WHEN** weitere Syncs folgen und Kalender oder Körper-Tab danach neu laden
- **THEN** liest die App Apple Health bis zur nächsten Rückkehr nicht erneut

### Requirement: Schalter und Freigabe der Gewichtsübernahme

Der Schalter „Gewicht automatisch übernehmen“ unter „Mehr → Apple Health“ SHALL je Installation gespeichert und standardmäßig an sein; aus, übernimmt die App nichts automatisch, auch kein laufender Lauf. Die Übernahme MUST NOT selbst nach Berechtigungen fragen und startet erst, wenn auf dieser Installation schon einmal die gemeinsame Health-Anfrage nach einer Nutzeraktion gestellt wurde. Fehler und fehlender Zugriff werden still übersprungen; danach laden Kalender und Körper-Tab neu.

#### Scenario: Ausschalten während eines Laufs
- **GIVEN** die Übernahme schreibt gerade Messungen mehrerer Tage
- **WHEN** der Nutzer den Schalter ausschaltet, während der zweite Tag gespeichert wird
- **THEN** bleibt nur der erste Tag übernommen und kein weiterer Tag wird geschrieben

#### Scenario: Speichern beim Ausschalten scheitert
- **GIVEN** der Schalter ist an
- **WHEN** der Nutzer ihn ausschaltet und das Speichern scheitert
- **THEN** bleibt der Schalter an, und die Übernahme läuft weiter

#### Scenario: Schalter aus
- **GIVEN** der Schalter „Gewicht automatisch übernehmen“ ist aus
- **WHEN** die App öffnet und Apple Health eine neue Messung enthält
- **THEN** übernimmt die App nichts; nach einer Neuinstallation ist der Schalter an

#### Scenario: Gewichtsübernahme ohne frühere Anfrage
- **GIVEN** auf dieser Installation wurde noch nie nach Apple Health gefragt und Apple Health enthält eine fremde Messung
- **WHEN** die App öffnet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und übernimmt nichts
- **AND** nach der gemeinsamen Anfrage, gleich ob aus Check-in, Gewichtsimport, Schalter, einer anderen Health-Funktion oder „Apple Health verbinden“, übernimmt sie bei jedem Öffnen selbst

### Requirement: Gewichtsübernahme erst nach vollständigem Pull

Jeder Lauf der automatischen Gewichtsübernahme MUST einen vollständigen Pull in der aktuellen Vordergrundphase voraussetzen, damit „Eingabe behalten“ auch für Check-ins anderer Geräte und des KI-Assistenten gilt. Der erste vollständige Pull, der nach dem Öffnen oder einer Rückkehr beginnt, startet die Übernahme; ohne ihn übernimmt die App nichts. Ein Lauf schreibt nur in der Vordergrundphase, in der er begann.

#### Scenario: Server-Eingabe bleibt
- **GIVEN** auf dem Server liegt für heute ein von Hand eingegebener Check-in mit 82,0 kg, den das Gerät noch nicht gezogen hat, und Apple Health enthält für heute 80,4 kg einer Waage
- **WHEN** die App zurückkehrt, Kalender oder Körper-Tab laden und danach der Pull läuft
- **THEN** übernimmt die App vor dem Pull nichts, und nach dem Pull bleibt das Gewicht 82,0 kg ohne neue Änderung für den Server

#### Scenario: Pull scheitert
- **GIVEN** der Gewicht-Lesezugriff wurde schon angefragt und der Pull scheitert
- **WHEN** die App öffnet oder Kalender und Körper-Tab laden
- **THEN** liest die App kein Gewicht aus Apple Health und legt keinen Check-in an

#### Scenario: Verlassen während eines Laufs
- **GIVEN** die Übernahme liest nach dem Pull gerade Apple Health
- **WHEN** der Nutzer die App verlässt und zurückkehrt
- **THEN** schreibt der alte Lauf keinen Check-in, und erst der Pull der neuen Phase startet einen eigenen Lauf

#### Scenario: Pull vor dem Verlassen
- **GIVEN** ein Sync, etwa vom Sync-Bildschirm, beginnt, und der Nutzer verlässt die App, bevor sein Pull endet
- **WHEN** nach der Rückkehr ein weiterer Sync diesen Lauf mitnutzt
- **THEN** startet sein Pull keine Übernahme; erst ein Pull, der nach der Rückkehr beginnt

#### Scenario: Verlassen während des ersten Pulls
- **GIVEN** der erste Sync nach Anmeldung oder Kontowiederherstellung zieht noch
- **WHEN** der Nutzer die App verlässt und zurückkehrt, bevor dieser Pull endet
- **THEN** gibt dieser Pull keine Übernahme frei; erst ein Pull, der nach der Rückkehr beginnt

### Requirement: Krafttrainings automatisch in Apple Health sichern

Mit dem Schalter „Trainings automatisch sichern“ (Mehr → Apple Health, je Installation, standardmäßig an) MUST die App eigene Krafttrainings nach Serverbestätigung ohne Nutzeraktion exportieren, beim Öffnen, bei Rückkehr und nach dem Sync noch nicht oder in älterer Version exportierte der letzten 35 Tage nachziehen und in Gainer gelöschte exportierte Trainings in Apple Health löschen. Ohne Schreibrecht oder bei ausgeschaltetem Schalter MUST nichts automatisch geschehen.

#### Scenario: Training nach Serverbestätigung sichern
- **GIVEN** der Schalter ist an und Gainer darf Workouts schreiben
- **WHEN** ein beendetes Krafttraining vom Server bestätigt ist
- **THEN** exportiert die App es ohne Nutzeraktion nach Apple Health und vermerkt die Server-Version im Ledger

#### Scenario: Geändertes Training ersetzen
- **GIVEN** ein exportiertes Krafttraining mit Server-Version 2 im Ledger
- **WHEN** es nach einer Änderung mit Server-Version 3 vorliegt
- **THEN** exportiert die App es mit Version 3 und HealthKit ersetzt den Eintrag; ein unverändertes Training mit Version 2 wird nicht erneut geschrieben

#### Scenario: Gelöschtes Training entfernen
- **GIVEN** ein exportiertes Krafttraining
- **WHEN** der Nutzer es in Gainer löscht
- **THEN** löscht die App nur Gainers eigenes Workout mit dessen Sync-Identifier aus Apple Health und setzt das Ledger auf `deleted`; ein Fehler bleibt als wiederholbar stehen
- **AND** die Löschung eines nie exportierten Trainings ruft Apple Health nicht auf

#### Scenario: Schreibrecht einmal nach dem Beenden anfragen
- **GIVEN** der Schalter ist an und die gemeinsame Health-Anfrage würde noch etwas fragen, etwa das noch unbestimmte Workout-Schreibrecht
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health
- **AND** erst nach dem Beenden eines Trainings oder einer Cardio-Einheit stellt sie genau einmal die gemeinsame Anfrage

#### Scenario: Puls-Schreibrecht trotz erlaubtem Workout fehlt
- **GIVEN** das Workout-Schreibrecht ist schon erlaubt, Puls, Distanz und Energie sind noch unbestimmt
- **WHEN** der Nutzer ein Training oder eine Cardio-Einheit beendet
- **THEN** stellt die App genau einmal die gemeinsame Anfrage, die auch die fehlenden Typen enthält, bevor sie sichert, damit Cardio nicht ohne Puls in Apple Health landet
- **AND** automatische Läufe sichern Cardio-Einheiten und Krafttrainings mit Pulsreihe erst nach dieser Antwort, auch eine schon vor dem Dialog gespeicherte; Krafttrainings ohne Pulsreihe sichern sie weiter
- **AND** bei verweigertem Workout fragt das Beenden nicht

#### Scenario: Schreibrecht verweigert
- **GIVEN** der Schalter ist an und der Workout-Schreibzugriff ist verweigert
- **WHEN** der Nutzer Mehr → Apple Health öffnet oder aus den iOS-Einstellungen zurückkehrt
- **THEN** liest die App den Zugriff ohne Dialog und erklärt unter dem Schalter, wie er sich in iOS unter Health → Datenzugriff & Geräte → Gainer erlauben lässt, statt eine Nachfrage anzukündigen

#### Scenario: Schalter aus
- **GIVEN** der Schalter ist aus
- **WHEN** ein Training beendet, geändert oder gelöscht wird
- **THEN** schreibt und löscht die App nichts in Apple Health und fragt nicht; der Export über „Mehr → Apple Health“ funktioniert weiter

#### Scenario: Exportfehler beim Beenden
- **GIVEN** Apple Health meldet beim automatischen Export einen Fehler
- **WHEN** der Nutzer ein Training beendet
- **THEN** ist das Training beendet und gespeichert, der Fehler steht wiederholbar im Ledger und der nächste Lauf versucht es erneut

### Requirement: Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern, in einer gemeinsamen Anfrage für alle Typen der iPhone-App. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung und Gewicht in Check-ins, der Taille sowie nach Freigabe Tagesaktivität, Erholung und Workouts.

#### Scenario: Health-Zugriff nicht erteilt
- **GIVEN** der Nutzer erlaubt keinen Health-Zugriff oder es werden keine Werte geliefert
- **WHEN** er Körpertracking und Training verwendet
- **THEN** funktionieren manuelle Check-ins und Workouts weiter und die App erklärt den fehlenden Datenstand ohne erfundene Werte

#### Scenario: Schritte beim Laden der Übersicht übernehmen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht lädt
- **THEN** speichert der Check-in 11.800 Schritte, die Änderung wird synchronisiert, und Gewicht und Schlaf bleiben unverändert

#### Scenario: Körperzusammensetzung beim Laden übernehmen
- **GIVEN** der Check-in von gestern hat kein Körperfett und Apple Health meldet für gestern 23,0 %
- **WHEN** die Übersicht oder der Körper-Tab lädt
- **THEN** speichert der Check-in 23,0 % Körperfett, die Änderung wird synchronisiert, und Gewicht, Schritte und Schlaf bleiben unverändert

#### Scenario: Gewichtsimport stellt die gemeinsame Anfrage
- **GIVEN** Gainer hat auf diesem Gerät noch nicht nach Apple Health gefragt
- **WHEN** der Nutzer den Gewichtsimport für einen Zeitraum ausdrücklich startet
- **THEN** stellt die App die gemeinsame Anfrage für alle Typen, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert

#### Scenario: Import erst nach Freigabe
- **GIVEN** der Nutzer hat den Import unter „Mehr → Apple Health“ noch nicht freigegeben
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und liest nichts
- **AND** nach „Zugriff erlauben und übernehmen“ stellt sie die gemeinsame Anfrage, falls diese noch etwas fragen würde, und übernimmt danach bei jedem Öffnen selbst

#### Scenario: Eine Anfrage für alle Health-Funktionen
- **GIVEN** Apple Health ist verfügbar und Gainer hat auf diesem Gerät noch nie nach Apple Health gefragt
- **WHEN** der Nutzer ein Check-in-Formular öffnet und danach das Datum wechselt, „Zugriff erlauben und übernehmen“ und „Gewichte laden“ tippt, „Gewicht automatisch übernehmen“ einschaltet, ein Training und eine Cardio-Einheit beendet und eine Ruhemessung mit der Uhr startet
- **THEN** stellt die App genau eine Anfrage mit allen Typen, die die iPhone-App liest und schreibt, und keine dieser Funktionen fragt danach erneut

#### Scenario: Gleichzeitige Auslöser teilen sich eine Anfrage
- **GIVEN** die gemeinsame Anfrage würde noch etwas fragen
- **WHEN** zwei Auslöser kurz nacheinander kommen, etwa zwei schnell beendete Einheiten
- **THEN** stellt die App genau eine Anfrage, und beide Auslöser warten auf deren Antwort

#### Scenario: Neue Typen nach einem Update
- **GIVEN** Gainer hat schon einmal nach Apple Health gefragt, und eine neue App-Version liest oder schreibt einen weiteren Typ
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht
- **AND** erst die nächste Nutzung einer Health-Funktion stellt die gemeinsame Anfrage erneut, und iOS fragt darin nur nach dem Neuen

#### Scenario: Keine Anfrage ohne offene Typen
- **GIVEN** die gemeinsame Anfrage würde nichts mehr fragen
- **WHEN** der Nutzer eine Health-Funktion nutzt
- **THEN** stellt die App keine Anfrage

### Requirement: Verbindung zu Apple Health

„Mehr → Apple Health“ SHALL ganz oben einen Abschnitt „Verbindung“ zeigen, der beim Öffnen und bei jeder Rückkehr in die App ohne Dialog liest, ob die gemeinsame Health-Anfrage noch etwas fragen würde. Ist das so, MUST er sie als Aktion anbieten; sonst zeigt er „Verbunden“, ohne einen Lesezugriff zu behaupten. Ohne Apple Health auf dem Gerät MUST der Abschnitt entfallen. Ein abgelehntes Schreibrecht erklärt weiter „Trainings sichern“.

#### Scenario: Noch nie verbunden
- **GIVEN** Apple Health ist verfügbar und Gainer hat auf diesem Gerät noch nie nach Apple Health gefragt
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Verbindung“ die Aktion „Apple Health verbinden“ und darunter „Ein Dialog für alles, was Gainer liest und schreibt: Gewicht, Körperwerte, Schlaf, Schritte, aktive Energie, Trainings, Puls, Ruhepuls und HRV. Einzelnes kannst du dort abwählen.“
- **AND** nach dem Tippen stellt die App die gemeinsame Anfrage, und nach der Antwort zeigt der Abschnitt „Status · Verbunden“

#### Scenario: Verbunden
- **GIVEN** die gemeinsame Anfrage würde nichts mehr fragen
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Status · Verbunden“ ohne Aktion und darunter „Ob Gainer lesen darf, verrät iOS keiner App. Ändern kannst du alles in Health → Datenzugriff & Geräte → Gainer.“

#### Scenario: Neue Daten nach einem Update
- **GIVEN** Gainer hat auf diesem Gerät schon nach Apple Health gefragt, und die gemeinsame Anfrage würde wegen neuer Typen wieder etwas fragen
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Status · Neue Daten“, die Aktion „Freigaben ergänzen“ und darunter „Diese Version nutzt weitere Daten aus Apple Health. Ein Dialog fragt nur das Neue ab.“

#### Scenario: Ohne Apple Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** fehlt der Abschnitt „Verbindung“, und die übrigen Abschnitte bleiben

#### Scenario: Rückkehr aus den Einstellungen
- **GIVEN** „Mehr → Apple Health“ ist offen
- **WHEN** der Nutzer aus der Health-App oder den iOS-Einstellungen zurückkehrt
- **THEN** liest der Abschnitt den Stand neu, ohne einen Dialog zu zeigen

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0 oder 1,3
- **WHEN** der Abschnitt „Verbindung“ in einem seiner drei Zustände erscheint
- **THEN** läuft nichts über und alle Texte bleiben lesbar

### Requirement: Puls im Krafttraining nach Apple Health

Beim Sichern eines Krafttrainings mit Pulsreihe MUST die App die Werte als Pulsproben zum Workout schreiben, sofern Gainer Puls schreiben darf, außer im Zeitraum liegen schon Pulsproben der Gainer-Watch-App. Ein erneutes Sichern nach einer Änderung MUST die Proben der alten Version ersetzen, das Löschen des Trainings MUST Gainers Pulsproben dazu entfernen. Proben anderer Apps und Geräte MUST unberührt bleiben.

#### Scenario: Training mit Gurt sichern
- **GIVEN** ein beendetes Krafttraining mit Pulsreihe vom Gurt, Gainer darf Workouts und Puls schreiben
- **WHEN** die App es nach Apple Health sichert
- **THEN** stehen das Workout und je 5-s-Wert eine Pulsprobe in Apple Health, dem Workout zugeordnet

#### Scenario: Uhr hat schon Proben geschrieben
- **GIVEN** ein Krafttraining mit Pulsreihe der Apple Watch, und die Gainer-Watch-App hat im Zeitraum Pulsproben geschrieben
- **WHEN** die App es nach Apple Health sichert
- **THEN** schreibt sie nur das Workout ohne eigene Pulsproben

#### Scenario: Ganztägige Uhrmessung
- **GIVEN** ein Krafttraining mit Pulsreihe vom Gurt, im Zeitraum liegen nur Pulsproben der Uhr ohne Gainer-Sitzung
- **WHEN** die App es nach Apple Health sichert
- **THEN** schreibt sie die Pulsproben des Gurts

#### Scenario: Geänderte Pulsreihe ersetzen
- **GIVEN** ein exportiertes Krafttraining mit Pulsproben in Server-Version 2
- **WHEN** es mit Server-Version 3 erneut gesichert wird
- **THEN** stehen nur die Pulsproben von Version 3 in Apple Health

#### Scenario: Training mit Pulsproben löschen
- **GIVEN** ein exportiertes Krafttraining mit Gainers Pulsproben
- **WHEN** der Nutzer es in Gainer löscht
- **THEN** entfernt die App Workout und Gainers Pulsproben dazu aus Apple Health, Proben anderer Apps bleiben

#### Scenario: Puls-Schreibrecht verweigert
- **GIVEN** Gainer darf Workouts, aber keinen Puls schreiben
- **WHEN** die App ein Krafttraining mit Pulsreihe sichert
- **THEN** schreibt sie das Workout ohne Pulsproben

### Requirement: Energie und Aktivitätstyp im Krafttraining-Export

Beim Sichern eines Krafttrainings MUST das Workout als `traditionalStrengthTraining` mit `totalEnergyBurned` gleich der gespeicherten Energie geschrieben werden. Eine eigene Probe aktiver Energie über Start bis Ende MUST die App nur schreiben, wenn die Methode nicht `watch` ist und im Zeitraum keine Energieproben einer Apple Watch liegen, auch nicht aus der ganztägigen Messung. Ohne Energie MUST beides fehlen; eine Änderung von Energie oder Methode MUST das Workout ersetzen.

#### Scenario: Training ohne Uhr
- **GIVEN** ein beendetes Krafttraining mit 200 kcal Methode `met`, keine Uhrproben im Zeitraum
- **WHEN** die App es nach Apple Health sichert
- **THEN** steht ein Krafttraining (`traditionalStrengthTraining`) mit 200 kcal und eine Energieprobe über das Training in Apple Health

#### Scenario: Getragene Uhr
- **GIVEN** ein Krafttraining mit 200 kcal Methode `met`, im Zeitraum liegen Energieproben der Apple Watch
- **WHEN** die App es sichert
- **THEN** trägt das Workout 200 kcal, aber die App schreibt keine eigene Energieprobe

#### Scenario: Methode der Uhr
- **GIVEN** ein Krafttraining mit Methode `watch`
- **WHEN** die App es sichert
- **THEN** trägt das Workout die Energie ohne eigene Energieprobe

#### Scenario: Ohne Energie
- **GIVEN** ein Krafttraining ohne Energie
- **WHEN** die App es sichert
- **THEN** hat das Workout keine Gesamtenergie und es gibt keine Energieprobe

### Requirement: Erholungswerte aus Apple Health

Nach der gemeinsamen Health-Anfrage MUST die App bei Start und Rückkehr je lokalem Tag der letzten 35 Tage Schlaf (Zu Bett bis Aufgestanden, 18:00 Vortag bis 14:00), den jüngsten Ruhepuls und das Mittel der HRV (SDNN) im Schlaffenster als `DailyRecoveryDay` speichern, nur bei Änderung. Ein fehlender Wert MUST leer bleiben, nie 0, und DARF keinen gespeicherten löschen. Nächte nur aus Gainer-Proben zählen nicht. Check-ins MUST unverändert bleiben.

#### Scenario: Werte ohne Check-in
- **GIVEN** Apple Health enthält für heute Schlaf von 23:10 bis 6:45, Ruhepuls 56 bpm und SDNN 48 und 53 ms um 2:00 und 5:00 Uhr, und es gibt keinen Check-in
- **WHEN** die App startet oder zurückkehrt
- **THEN** sind für heute 455 Minuten Schlaf, Ruhepuls 56 bpm und HRV 51 ms gespeichert, und es entsteht kein Check-in

#### Scenario: HRV nur aus dem Schlaf
- **GIVEN** SDNN-Proben um 3:00 Uhr mit 50 ms und um 15:00 Uhr mit 20 ms bei Schlaf von 23:10 bis 6:45
- **WHEN** die App übernimmt
- **THEN** ist die HRV des Tages 50 ms; ohne Schlaf in Apple Health bleibt sie leer

#### Scenario: Unverändert oder nicht mehr geliefert
- **GIVEN** für gestern sind Schlaf, Ruhepuls und HRV gespeichert
- **WHEN** Apple Health dieselben Werte oder für gestern nichts mehr liefert
- **THEN** speichert die App nichts neu, und die gespeicherten Werte bleiben

#### Scenario: Eigener Check-in bleibt
- **GIVEN** der Check-in von heute hat 420 Minuten Schlaf, Ruhepuls 60 bpm und HRV 40 ms, und Apple Health liefert andere Werte
- **WHEN** die App übernimmt
- **THEN** bleibt der Check-in unverändert

#### Scenario: Eigene Schlafproben
- **GIVEN** die Nacht enthält nur Schlafproben, die Gainer geschrieben hat
- **WHEN** die App übernimmt
- **THEN** bleiben Schlaf und HRV des Tages leer

#### Scenario: Ruhepuls noch nicht freigegeben
- **GIVEN** Gainer hat vor einem Update nach Schlaf und HRV gefragt, nach dem Ruhepuls aber noch nicht
- **WHEN** die App startet oder zurückkehrt
- **THEN** übernimmt sie Schlaf und HRV, der Ruhepuls bleibt leer, und es erscheint kein Dialog

#### Scenario: Dialog beantwortet
- **GIVEN** eine Health-Funktion stellt nach einer Nutzeraktion die gemeinsame Health-Anfrage, und diese zeigt einen Dialog
- **WHEN** der Nutzer ihn beantwortet
- **THEN** übernimmt die App die Werte sofort; eine spätere Anfrage ohne Dialog löst für sich allein keinen weiteren Abruf aus

### Requirement: Erholungswerte auf dem Server

Der Server MUST je Nutzer und Datum höchstens einen Tag mit Schlaf (1–1440 min), Ruhepuls (25–150 bpm) und HRV als SDNN (1–300 ms) halten, jeder Wert optional. Er MUST Basisversionen prüfen, Nutzer isolieren und die Werte bei der Kontolöschung löschen; der Datenexport MUST sie enthalten.

#### Scenario: Zwei Nutzer am selben Tag
- **GIVEN** Nutzer A und B haben Erholungswerte für denselben Tag gespeichert
- **WHEN** A seine Werte liest, exportiert oder sein Konto löscht
- **THEN** betrifft das nur die Werte von A

#### Scenario: Unzulässiger Wert
- **WHEN** ein Gerät Ruhepuls 24 bpm, HRV 0 ms oder 1441 Minuten Schlaf sendet
- **THEN** lehnt der Server die Änderung ab und speichert nichts

### Requirement: Vergleich mit dem eigenen Schnitt

App und Server SHALL Schlaf, Ruhepuls und HRV eines Tages getrennt mit dem Mittel der vorhandenen Werte der 28 Tage davor vergleichen (`recovery-baseline-v1`), erst ab 14 Werten. Auffällig ist ein Wert nur ab einer Stichproben-Standardabweichung und mindestens 30 min, 3 bpm bzw. 10 % Abstand. Beim Schlaf gilt der Check-in vor Apple Health; Ruhepuls und HRV MUST nur aus Apple Health stammen. Einen gemeinsamen Wert MUST es nicht geben.

#### Scenario: Auffälliger Ruhepuls
- **GIVEN** 14 Tage mit Ruhepuls abwechselnd 55 und 57 bpm und heute 62 bpm
- **WHEN** App oder Server vergleichen
- **THEN** ist der Schnitt 56, die Differenz 6 und der Wert über dem Schnitt

#### Scenario: Mindestabstand
- **GIVEN** 14 Tage mit Ruhepuls 56 bpm und heute 58 bzw. 59 bpm
- **WHEN** App oder Server vergleichen
- **THEN** ist 58 im üblichen Bereich und 59 über dem Schnitt

#### Scenario: Zu wenige Tage
- **GIVEN** in den 28 Tagen davor gibt es 13 Werte, ein weiterer liegt 29 Tage zurück
- **WHEN** App oder Server vergleichen
- **THEN** gibt es keinen Schnitt, sondern „zu wenige Tage“ mit 13

#### Scenario: Messmethoden bleiben getrennt
- **GIVEN** 20 Check-ins mit HRV aus der geführten Messung und keine HRV aus Apple Health
- **WHEN** App oder Server vergleichen
- **THEN** gibt es für die HRV weder Wert noch Schnitt

### Requirement: Gruppe Erholung im Check-in-Tab

Der Check-in-Tab SHALL unter „Heute“ die Gruppe „Erholung“ mit je einer Zeile für Schlaf, Ruhepuls und „HRV (SDNN, Apple Watch)“ zeigen: Wert von heute und darunter den Vergleich in Worten. Eine Zeile fehlt, wenn es in den letzten 28 Tagen und heute keinen Wert gab. Die Gruppe MUST keine Warnfarbe und keinen Gesamtwert zeigen und auf den Zeitraum und die fehlende medizinische Bewertung hinweisen. VoiceOver MUST jede Zeile als ein Element lesen.

#### Scenario: Vergleich in Worten
- **GIVEN** heute Ruhepuls 62 bpm bei Schnitt 56, HRV 38 ms bei Schnitt 52 und Schlaf 7 h 18 min bei Schnitt 7 h 5 min
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter Ruhepuls „6 über deinem Schnitt (56 bpm)“, unter HRV „14 ms unter deinem Schnitt (52 ms)“ und unter Schlaf „im üblichen Bereich (Schnitt 7 h 5 min)“

#### Scenario: Zu wenige Tage und kein Wert heute
- **GIVEN** Ruhepuls liegt heute und an 5 Tagen davor vor, HRV nur an früheren Tagen
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter Ruhepuls „Vergleich ab 14 Tagen, bisher 5“ und unter HRV „heute noch kein Wert“

#### Scenario: Ohne Erholungswerte
- **GIVEN** es gibt weder Werte aus Apple Health noch Schlaf in Check-ins
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** fehlt die Gruppe

#### Scenario: Schlaf nicht doppelt
- **GIVEN** der Check-in von heute hat Schlaf, Ruhepuls und HRV aus einer geführten Messung
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht der Schlaf nur unter „Erholung“, und Ruhepuls und HRV unter „Heute“ tragen „aus dem Check-in“

#### Scenario: Erholung bei großer Schrift
- **GIVEN** die Textgröße ist 1,3 oder 2,0
- **WHEN** die Gruppe erscheint
- **THEN** läuft nichts über und alle Texte bleiben lesbar

### Requirement: Körpermaße erfassen

Der Nutzer SHALL Taille, Hüfte, Brust sowie Oberarm und Oberschenkel je links und rechts in cm mit höchstens einer Nachkommastelle erfassen können, je Tag, einzeln und ohne Check-in. Ein nicht gemessenes Maß MUST leer bleiben und MUST NOT als 0 erscheinen. App und Server MUST dieselben Grenzen einschließlich prüfen: Taille, Hüfte und Brust 40–250 cm, Oberarm 10–100 cm, Oberschenkel 20–150 cm.

#### Scenario: Ein einzelnes Maß ohne Check-in
- **GIVEN** für heute gibt es keinen Check-in
- **WHEN** der Nutzer nur die Taille mit 82,5 cm sichert
- **THEN** ist die Messung gespeichert, die übrigen Maße sind leer und es entsteht kein Check-in

#### Scenario: Grenzen
- **GIVEN** das Formular ist offen
- **WHEN** der Nutzer für die Taille 39,9 oder 82,55 einträgt und sichert
- **THEN** steht am Feld „Zwischen 40 und 250 cm, höchstens eine Nachkommastelle.“ und nichts wird gespeichert
- **AND** 40 und 250 cm werden angenommen

#### Scenario: Nutzerisolation
- **GIVEN** zwei Nutzer haben am selben Tag gemessen
- **WHEN** einer seine Messungen liest oder ändert
- **THEN** sieht und ändert er nur seine eigenen

### Requirement: Formular für Körpermaße

Das Sheet „Maße“ SHALL den Tag über die Datums-Chips wählen und zukünftige Tage sperren. Platzhalter ist der letzte frühere Wert je Maß. „Sichern“ MUST gesperrt sein, solange kein Maß eingetragen ist. Beim Datumswechsel MUST ausgefüllte bearbeitete Felder bleiben, alle anderen, auch geleerte, zeigen den neuen Tag. Gespeichert werden nur bearbeitete Felder. Schließen mit ungesicherter Eingabe MUST nachfragen; ein ungültiges Maß MUST ins Bild kommen und angesagt werden.

#### Scenario: Datum nach der Eingabe ändern
- **GIVEN** der Nutzer hat 82,5 cm Taille eingetragen und für gestern ist eine Hüfte von 98 cm gespeichert
- **WHEN** er „Gestern“ wählt und sichert
- **THEN** hat gestern Taille 82,5 cm und Hüfte 98 cm

#### Scenario: Hin und zurück mit gleichem Wert
- **GIVEN** für gestern ist die Taille mit 82,5 cm gespeichert und der Nutzer trägt für heute ebenfalls 82,5 cm ein
- **WHEN** er „Gestern“ und danach wieder „Heute“ wählt
- **THEN** steht 82,5 weiter im Feld Taille

#### Scenario: Eingabe zurückgenommen
- **GIVEN** für gestern ist die Taille mit 82,5 cm gespeichert, und der Nutzer hat für heute eine Taille getippt und wieder geleert
- **WHEN** er „Gestern“ wählt, die Brust einträgt und sichert
- **THEN** zeigt das Feld Taille 82,5, und der Wert bleibt gespeichert

#### Scenario: Mitgenommene Eingabe geleert
- **GIVEN** für gestern ist die Taille mit 90 cm gespeichert, und der Nutzer hat für heute 82 cm eingetragen
- **WHEN** er „Gestern“ wählt, das Feld Taille leert, die Brust einträgt und sichert
- **THEN** zeigt das leere Feld 90 als Platzhalter, und die 90 cm bleiben gespeichert

#### Scenario: Fehler außerhalb des Bilds
- **GIVEN** ein ungültiger Wert für die Taille und das Formular ist bis zum Oberschenkel gescrollt
- **WHEN** der Nutzer sichert
- **THEN** scrollt das Formular zur Taille, und VoiceOver nennt Maß und Grenzen

#### Scenario: Wert leeren
- **GIVEN** eine Messung mit Taille und Hüfte
- **WHEN** der Nutzer das Feld Hüfte leert und sichert
- **THEN** bleibt die Taille, und die Hüfte dieses Tages ist leer

#### Scenario: Platzhalter wird nicht gespeichert
- **GIVEN** die letzte Brustmessung war 101 cm
- **WHEN** der Nutzer nur die Taille einträgt und sichert
- **THEN** bleibt die Brust dieses Tages leer

### Requirement: Ersetzter Wert und Schließen im Formular für Körpermaße

Trägt ein Feld eine mitgenommene Eingabe, die einen anderen gespeicherten Wert des gewählten Tages ersetzen würde, MUST das Formular ihn unter dem Feld als „bisher 90 cm“ nennen, auch für VoiceOver; „Sichern“ fragt nicht nach. Leeren einer mitgenommenen Eingabe MUST den gespeicherten Wert behalten und als Platzhalter zeigen. Die Rückfrage bei ungesicherter Eingabe MUST für X, Wischen, Tippen auf den Hintergrund und Zurück gleich gelten.

#### Scenario: Mitgenommene Eingabe ersetzt einen Wert
- **GIVEN** für gestern ist die Taille mit 90 cm gespeichert, und der Nutzer hat bei „Heute“ 83 eingetragen
- **WHEN** er „Gestern“ wählt
- **THEN** steht unter dem Feld „bisher 90 cm“, VoiceOver nennt es mit dem Feld, und „Sichern“ speichert 83 cm ohne Rückfrage

#### Scenario: Nichts zu ersetzen
- **GIVEN** der Nutzer hat bei „Heute“ 83 cm Taille eingetragen
- **WHEN** er einen Tag ohne Taille oder mit 83 cm Taille wählt oder das mitgenommene Feld leert
- **THEN** steht kein „bisher“ unter dem Feld, und das geleerte Feld zeigt den gespeicherten Wert als Platzhalter

#### Scenario: Schließen mit ungesicherter Eingabe
- **GIVEN** eine ungesicherte Eingabe im Formular
- **WHEN** der Nutzer das X antippt, nach unten wischt, auf den Hintergrund tippt oder zurückgeht
- **THEN** fragt das Formular jedes Mal nach, und „Weiter bearbeiten“ behält die Eingabe

#### Scenario: Schließen ohne Eingabe
- **GIVEN** das geöffnete Formular ohne ungesicherte Eingabe
- **WHEN** der Nutzer es auf einem der vier Wege schließt
- **THEN** schließt es sofort ohne Rückfrage

### Requirement: Seite Körpermaße

Der Check-in-Tab SHALL nach dem Körperziel die Gruppe „Fortschritt“ mit der Zeile „Körpermaße“ zeigen. Die Seite SHALL je gemessenem Maß den letzten Wert und die Veränderung zur vorherigen Messung desselben Maßes nennen, ohne Bewertung durch Farbe, und darunter alle Messungen, neueste zuerst. Antippen öffnet das Formular des Tages; Wischen und langes Drücken löschen die Messung nach Rückfrage, auch als VoiceOver-Aktion. Tage ohne Werte MUST NOT erscheinen.

#### Scenario: Veränderung zur vorherigen Messung
- **GIVEN** Taille 84 cm am 12. Oktober, eine Messung nur der Hüfte im November und Taille 82,5 cm am 12. Dezember
- **WHEN** der Nutzer die Seite öffnet
- **THEN** steht bei Taille „82,5 cm“ und „−1,5 cm seit 12. Okt.“

#### Scenario: Erste Messung
- **GIVEN** die Brust wurde einmal gemessen
- **WHEN** der Nutzer die Seite öffnet
- **THEN** nennt die Zeile den Wert und das Datum der Messung, aber keine Veränderung

#### Scenario: Messung löschen
- **GIVEN** zwei Messungen
- **WHEN** der Nutzer die neuere löscht und bestätigt
- **THEN** verschwindet sie, „Aktuell“ zeigt die ältere, und nach dem Sync fehlt sie auf allen Geräten

#### Scenario: Noch keine Messung
- **GIVEN** es gibt keine Messung
- **WHEN** der Nutzer die Seite öffnet
- **THEN** nennt sie Nutzen und Speicherort und bietet „Maße eintragen“ an

### Requirement: Verlauf eines Körpermaßes

Antippen eines Maßes SHALL seinen Verlauf als Liniendiagramm über „3 Monate“, „1 Jahr“ (Standard) oder „Alles“ öffnen, darunter Zeitraum, Veränderung vom ersten zum letzten Wert des Zeitraums und die einzelnen Werte. Die x-Achse MUST die Zeitabstände wiedergeben. VoiceOver MUST Anzahl, ersten und letzten Wert statt der Grafik nennen.

#### Scenario: Veränderung im Zeitraum
- **GIVEN** Taille 86 cm im Januar, 84 cm im Oktober und 82,5 cm im Dezember
- **WHEN** der Nutzer „1 Jahr“ und danach „3 Monate“ wählt
- **THEN** steht erst „−3,5 cm im Zeitraum“ und danach „−1,5 cm im Zeitraum“

#### Scenario: Ein Wert oder keiner
- **GIVEN** im gewählten Zeitraum liegt nur ein Wert
- **WHEN** der Verlauf erscheint
- **THEN** zeigt er den Punkt ohne Veränderung
- **AND** ohne Wert im Zeitraum steht „Keine Messung in diesem Zeitraum.“

### Requirement: Körpermaße auf dem Server

Der Server SHALL je Nutzer und lokalem Datum höchstens eine Messung mit Version speichern. Der Export der eigenen Daten MUST sie enthalten, die Kontolöschung MUST sie entfernen. Körpermaße MUST NOT in Teilen-Links, KI-Anfragen, Kalorienrechner, Trainingsempfehlungen oder Logs eingehen.

#### Scenario: Export und Löschung
- **GIVEN** ein Nutzer hat eine Messung mehrfach geändert
- **WHEN** er exportiert und sein Konto danach gelöscht wird
- **THEN** enthält der Export die neueste Fassung genau einmal, und nach der Löschung gibt es keine seiner Messungen mehr

### Requirement: Taille nach Apple Health

Eine in der App gesicherte Taille MUST genau einmal als Gainer-Wert des Tages in Apple Health stehen; eine Korrektur ersetzt ihn. Liegt für den Tag eine Messung einer anderen Quelle vor und noch kein Gainer-Wert, MUST die App keinen schreiben. Ohne Freigabe oder bei Fehlern SHALL das Sichern und jeder andere Health-Abgleich nutzbar bleiben. Werte des KI-Assistenten und anderer Geräte schreibt die App nicht nach Apple Health.

#### Scenario: Korrektur ersetzt den Wert
- **GIVEN** Apple Health enthält für heute keine Taille
- **WHEN** der Nutzer 82,5 cm sichert und danach auf 82 cm korrigiert
- **THEN** steht für heute genau ein Gainer-Wert mit 82 cm in Apple Health

#### Scenario: Messung einer anderen Quelle
- **GIVEN** Apple Health enthält für heute 83 cm einer anderen App und keinen Gainer-Wert
- **WHEN** der Nutzer 82 cm sichert
- **THEN** ist die Taille in Gainer 82 cm, und Gainer schreibt nichts nach Apple Health

#### Scenario: Apple Health scheitert
- **GIVEN** Apple Health ist nicht freigegeben oder lässt sich nicht lesen
- **WHEN** der Nutzer eine Taille sichert
- **THEN** schließt das Formular wie sonst, die Taille ist in Gainer gespeichert, und Apple Health bleibt unverändert

### Requirement: Automatische Übernahme der Taille

Nach dem ersten vollständigen Pull jeder Vordergrundphase SHALL die App je Tag der letzten 90 Tage die jüngste Taille anderer Quellen übernehmen, auf 0,1 cm gerundet und nur von 40 bis 250 cm; andere Maße des Tages bleiben. Gainers eigene Werte MUST NOT übernommen werden. Eine eingetragene Taille MUST bleiben, eine übernommene ersetzt nur eine neuere Messung desselben Tages. Eine auf diesem Gerät geleerte oder gelöschte Taille MUST NOT aus denselben Messungen zurückkommen.

#### Scenario: Tag mit nur einer Hüfte
- **GIVEN** für gestern ist nur die Hüfte mit 98 cm gespeichert, und Apple Health enthält für gestern 82,54 cm einer anderen App
- **WHEN** die Übernahme läuft
- **THEN** hat gestern Taille 82,5 cm und Hüfte 98 cm

#### Scenario: Eingetragene Taille bleibt
- **GIVEN** der Nutzer oder ein anderes Gerät hat für heute 84 cm eingetragen, und Apple Health enthält für heute 82 cm einer anderen App
- **WHEN** der Pull endet und die Übernahme läuft
- **THEN** bleibt die Taille 84 cm

#### Scenario: Neuere Messung ersetzt übernommene
- **GIVEN** für heute wurden 82 cm aus einer Messung von 8:00 Uhr übernommen
- **WHEN** eine andere App um 10:00 Uhr 81,5 cm schreibt und die Übernahme läuft
- **THEN** ist die Taille 81,5 cm

#### Scenario: Gelöschte Taille bleibt gelöscht
- **GIVEN** eine übernommene Taille, die der Nutzer auf diesem Gerät gelöscht hat
- **WHEN** die Übernahme erneut dieselben Messungen liest
- **THEN** bleibt die Taille leer
- **AND** eine neuere Messung desselben Tages wird übernommen

#### Scenario: Kein vollständiger Pull
- **GIVEN** der Pull ist gescheitert oder begann vor dem Verlassen der App
- **WHEN** Kalender oder Körper-Tab laden
- **THEN** übernimmt die App keine Taille

### Requirement: Schalter der Taillenübernahme

Der Schalter „Taille automatisch übernehmen“ unter „Mehr → Apple Health“ SHALL je Installation gespeichert und standardmäßig an sein. Aus, MUST die App keine Taille übernehmen, auch kein laufender Lauf; das Schreiben nach Apple Health steuert er nicht. Start, Rückkehr und Übernahme MUST NOT nach Berechtigungen fragen. Einschalten stellt die gemeinsame Anfrage, falls sie noch etwas fragen würde, und übernimmt sofort. Lässt sich der Stand nicht lesen, ist der Schalter deaktiviert.

#### Scenario: Ausschalten während eines Laufs
- **GIVEN** die Übernahme schreibt gerade Messungen mehrerer Tage
- **WHEN** der Nutzer den Schalter ausschaltet, während der erste Tag gespeichert wird
- **THEN** wird kein weiterer Tag übernommen

#### Scenario: Bestandsnutzer nach dem Update
- **GIVEN** Gainer hat vor dem Update nach Apple Health gefragt, aber noch nicht nach der Taille
- **WHEN** die App startet oder zurückkehrt
- **THEN** erscheint kein Dialog, und „Verbindung“ zeigt „Neue Daten“
- **AND** nach der nächsten Health-Aktion und deren Freigabe übernimmt die App die Taille

### Requirement: Taille auch in Apple Health löschen

Steht Gainers Wert des Tages in Apple Health, MUST „Messung löschen“ und das Sichern mit geleerter Taille fragen, ob er auch dort gelöscht wird, mit Abbrechen und dem Schalter „Auswahl merken und nicht mehr fragen“. Eine gemerkte Auswahl gilt ohne diese Frage und SHALL unter „Mehr → Apple Health“ änderbar sein. Steht dort keiner oder antwortet Apple Health nicht binnen einer Sekunde, bleibt Apple Health unberührt. Messungen anderer Quellen MUST NOT gelöscht werden.

#### Scenario: Auch in Apple Health löschen
- **GIVEN** Gainers Taille vom 12. Dezember steht in Apple Health
- **WHEN** der Nutzer die Messung löscht und „Auch in Apple Health löschen“ wählt
- **THEN** löscht die App zuerst die Messung in Gainer und danach nur Gainers Wert in Apple Health

#### Scenario: Abbrechen
- **GIVEN** der Dialog ist offen und „Auswahl merken und nicht mehr fragen“ ist an
- **WHEN** der Nutzer „Abbrechen“ tippt
- **THEN** bleibt alles gespeichert, und die App fragt beim nächsten Mal wieder
- **AND** nach geleerter Taille steht er mit seiner Eingabe wieder im Formular

#### Scenario: Gemerkte Auswahl
- **GIVEN** der Nutzer hat „Nur in Gainer löschen“ gemerkt
- **WHEN** er eine weitere Messung löscht
- **THEN** erscheint nur die Rückfrage „Messung löschen?“, und Gainers Wert bleibt in Apple Health
- **AND** unter „Mehr → Apple Health“ steht bei „Beim Löschen“ „Nur in Gainer löschen“

#### Scenario: Ein Löschen scheitert
- **GIVEN** der Nutzer hat „Auch in Apple Health löschen“ gewählt
- **WHEN** nur das Löschen in Apple Health scheitert
- **THEN** meldet die App „In Gainer gelöscht, in Apple Health nicht“
- **AND** scheitert das Löschen in Gainer, bleibt Apple Health unberührt

### Requirement: Fortschrittsfotos nur auf dem iPhone

Fortschrittsfotos SHALL nur als Dateien im App-Ordner des Kontos liegen, je Tag und Perspektive („Vorne“, „Seite“, „Hinten“) höchstens eines. Gespeichert wird ein neu kodiertes JPEG mit höchstens 2048 px langer Seite, ohne Standort und Aufnahmedaten, nur bei entsperrtem iPhone lesbar und im iPhone-Backup enthalten. Die App MUST NOT Fotos an Server, KI, Assistenten, Teilen-Links, Strava, Logs oder Diagnosedaten übertragen, sie bewerten oder analysieren.

#### Scenario: Foto mit Standort
- **GIVEN** ein Foto aus der Mediathek mit Standort und 4000 px langer Seite
- **WHEN** der Nutzer es hinzufügt
- **THEN** ist die gespeicherte Datei höchstens 2048 px lang und enthält weder Standort noch Kamera oder Aufnahmezeit

#### Scenario: Offline
- **GIVEN** das iPhone hat keine Verbindung
- **WHEN** der Nutzer Fotos hinzufügt, vergleicht und löscht
- **THEN** funktioniert alles, und nichts wartet auf einen Sync

### Requirement: Fortschrittsfoto hinzufügen und ersetzen

„Foto hinzufügen“ SHALL Tag (nicht in der Zukunft) und Perspektive wählen lassen und das Foto aufnehmen oder aus der Mediathek holen. Vor dem Ersetzen MUST die App fragen; das alte Foto geht erst, wenn das neue gespeichert ist. Abbruch oder Fehler MUST NOT Fotos ändern oder Reste hinterlassen. Schließen während der Auswahl bricht ab; während des Speicherns MUST der Nutzer das Formular nicht schließen können. Verweigerte Kamera nennt den Weg in die iOS-Einstellungen.

#### Scenario: Leere Kachel
- **GIVEN** am 12. Dezember gibt es nur „Vorne“
- **WHEN** der Nutzer die leere Kachel „Seite“ dieses Tages antippt
- **THEN** sind der 12. Dezember und „Seite“ vorausgewählt

#### Scenario: Leere Kachel eines künftigen Tages
- **GIVEN** nach einer Reise nach Westen ist wieder der 12. Dezember, und es gibt „Vorne“ vom 13. Dezember
- **WHEN** der Nutzer die leere Kachel „Seite“ des 13. Dezember antippt
- **THEN** ist der 12. Dezember vorausgewählt, und das Foto vom 13. Dezember bleibt sichtbar

#### Scenario: Uhr geht während der Auswahl zurück
- **GIVEN** am 12. Dezember wählt der Nutzer für diesen Tag ein Foto aus, das iOS noch lädt
- **WHEN** die Uhr vor dem Eintreffen auf den 11. Dezember zurückgeht
- **THEN** wird kein Foto gespeichert, das Formular nennt den Grund und wählt den 11. Dezember

#### Scenario: Speicher voll beim Ersetzen
- **GIVEN** ein Foto „Vorne“ von heute und kein freier Speicher
- **WHEN** der Nutzer es ersetzen will
- **THEN** nennt das Formular den Grund, und das bisherige Foto bleibt

#### Scenario: Mediathek antwortet nicht
- **GIVEN** der Nutzer hat ein Foto gewählt, das iOS erst aus iCloud lädt
- **WHEN** er das Formular vorher schließt
- **THEN** geht es zu, und das Foto wird nicht gespeichert

#### Scenario: Auswahl abgebrochen
- **GIVEN** die Mediathek ist geöffnet
- **WHEN** der Nutzer sie ohne Auswahl schließt
- **THEN** ist kein Foto dazugekommen, und das Formular bleibt offen

### Requirement: Seite Fortschrittsfotos

Die Gruppe „Fortschritt“ SHALL eine Zeile „Fortschrittsfotos“ zeigen. Die Seite SHALL die Tage mit Fotos, neueste zuerst, mit je drei Kacheln zeigen; eine fehlende Perspektive ist eine leere Kachel zum Hinzufügen. Sie MUST sagen, dass die Fotos nur auf diesem iPhone und in dessen Backup liegen, nicht im Datenexport. Eine nicht lesbare Datei MUST NOT die übrigen Fotos sperren und lässt sich löschen. VoiceOver nennt Perspektive, Datum und „nicht lesbar“, nie Bildinhalte.

#### Scenario: Beschädigte Datei
- **GIVEN** drei Tage mit Fotos, eine Datei ist beschädigt
- **WHEN** der Nutzer die Seite öffnet
- **THEN** zeigt ihre Kachel „Nicht lesbar“, VoiceOver sagt es dort ebenfalls, alle anderen Fotos erscheinen, und sie lässt sich löschen

#### Scenario: Abgebrochenes Ersetzen
- **GIVEN** nach einem Absturz liegen zwei Dateien für denselben Tag und dieselbe Perspektive im Ordner
- **WHEN** die Seite lädt
- **THEN** erscheint nur das neuere Foto, und das ältere ist entfernt

### Requirement: Fortschrittsfoto ansehen, ändern und löschen

Antippen SHALL das Foto im Vollbild mit Zoom, Tag und Perspektive öffnen. Dort SHALL der Nutzer Tag oder Perspektive ändern und das Foto nach Rückfrage löschen. Ist das Ziel einer Änderung belegt, MUST die App vor dem Ersetzen fragen. Löschen MUST die Datei und das im Speicher gehaltene Bild entfernen; eine frühere Fassung MUST NOT wieder erscheinen.

#### Scenario: Falscher Tag
- **GIVEN** ein Foto „Vorne“ vom 12. Dezember, und am 11. Dezember gibt es keines
- **WHEN** der Nutzer den Tag auf den 11. Dezember ändert
- **THEN** steht das Foto am 11. Dezember, und am 12. Dezember fehlt es

#### Scenario: Belegtes Ziel
- **GIVEN** „Vorne“ und „Seite“ vom selben Tag
- **WHEN** der Nutzer „Vorne“ zu „Seite“ ändert und die Rückfrage abbricht
- **THEN** bleiben beide Fotos unverändert

#### Scenario: Löschen scheitert
- **GIVEN** die Datei lässt sich nicht entfernen
- **WHEN** der Nutzer das Löschen bestätigt
- **THEN** meldet die App den Fehler, und das Foto bleibt sichtbar

### Requirement: Alle Fortschrittsfotos löschen

„Alle Fotos löschen“ SHALL nach einer Rückfrage jedes Foto entfernen. Lässt sich eine Datei nicht entfernen, MUST die App die übrigen trotzdem löschen und danach melden, dass nicht alle Fotos gelöscht wurden. An keiner Stelle darf dadurch eine ältere Fassung erscheinen.

#### Scenario: Eine Datei lässt sich nicht entfernen
- **GIVEN** Fotos von drei Tagen, und die Datei des ältesten lässt sich nicht entfernen
- **WHEN** der Nutzer „Alle löschen“ bestätigt
- **THEN** sind die beiden neueren Fotos gelöscht, das älteste bleibt sichtbar, und die App meldet „Nicht alle Fotos wurden gelöscht“

#### Scenario: Ältere Fassung lässt sich nicht entfernen
- **GIVEN** nach einem Absturz liegen zwei Fassungen an einer Stelle, und die ältere lässt sich nicht entfernen
- **WHEN** der Nutzer „Alle löschen“ bestätigt
- **THEN** bleibt dort die neuere Fassung sichtbar

### Requirement: Fortschrittsfotos vergleichen

Sobald eine Perspektive an zwei Tagen vorliegt, SHALL die Seite „Vergleichen“ anbieten: zwei Fotos derselben Perspektive nebeneinander, gleich groß und ohne Zuschnitt, darunter der Tag. Zu Beginn stehen links das älteste und rechts das neueste Foto; ab drei Tagen sind beide wählbar. Zur Wahl stehen nur Perspektiven mit zwei Tagen. Die App MUST NOT die Fotos bewerten. Scheitert ein Neuladen, MUST der Vergleich das sagen und „Erneut laden“ anbieten.

#### Scenario: Ältestes und neuestes Foto
- **GIVEN** „Vorne“ vom 1. Oktober, 1. November und 12. Dezember
- **WHEN** der Nutzer „Vergleichen“ öffnet
- **THEN** stehen der 1. Oktober links und der 12. Dezember rechts

#### Scenario: Nur ein Tag je Perspektive
- **GIVEN** „Vorne“ vom 1. Oktober und „Seite“ vom 12. Dezember
- **WHEN** der Nutzer die Seite öffnet
- **THEN** fehlt „Vergleichen“

#### Scenario: Neuladen scheitert
- **GIVEN** der Vergleich ist offen
- **WHEN** die App die Fotos neu lädt und den Ordner nicht lesen kann
- **THEN** zeigt der Vergleich „Die Fotos konnten nicht geladen werden.“ und „Erneut laden“, und nach Erfolg wieder beide Fotos
