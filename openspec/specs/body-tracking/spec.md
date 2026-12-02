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

#### Scenario: Weglassen erhält, ausdrückliches Leeren löscht

- **GIVEN** ein gespeicherter Check-in mit Körperfett und fettfreier Masse
- **WHEN** ein Hintergrund-Update die Felder nicht übergibt, bleiben sie erhalten
- **AND** wenn der Nutzer sie im Formular bewusst leert, speichert die App sie als leer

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

Der Check-in SHALL nur Datum, Gewicht, Körperfett, fettfreie Masse, Schlaf und Schritte zeigen; Körperfett und fettfreie Masse als optionale Zeilen direkt unter dem Gewicht, die fettfreie Masse mit der Fußnote „Alles außer Fett: Muskeln, Knochen, Wasser, Organe. Nicht die Muskelmasse deiner Waage.“. Berechnete Werte MUST NOT gespeichert werden. Kalorien, Protein, Kohlenhydrate und Fett MUST NOT mehr eingegeben werden; vorhandene Werte alter Check-ins bleiben beim Speichern erhalten.

#### Scenario: Neuer Check-in
- **GIVEN** der Nutzer öffnet einen neuen Check-in
- **WHEN** das Sheet erscheint
- **THEN** gibt es Felder für Gewicht und Schlaf, eine Anzeige für Schritte und keine Felder für Kalorien oder Makros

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
- **THEN** sind beide Felder mit der Health-Kennzeichnung vorbelegt
- **AND** gespeicherte Werte haben beim Bearbeiten Vorrang, und eine verspätete Health-Antwort überschreibt keine Eingabe und kein bewusstes Leeren
- **AND** ungültige Health-Proben oder eine fettfreie Masse ab dem Gewicht werden nicht vorbelegt

### Requirement: Gewicht aus und nach Apple Health

Das Gewicht SHALL mit dem jüngsten Apple-Health-Wert des Check-in-Tags vorausgefüllt werden und editierbar bleiben. Liegt für den Tag kein Health-Wert einer anderen Quelle vor, MUST das gespeicherte Gewicht nach Apple Health geschrieben werden, ohne bei erneutem Speichern Duplikate zu erzeugen.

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

Schlaf SHALL über „Zu Bett“ und „Aufgestanden“ erfasst und als Dauer in Minuten gespeichert werden. Eine vorhandene Schlafanalyse der vorangehenden Nacht MUST die Zeiten vorausfüllen. Ohne fremde Schlafdaten MUST manuell erfasster Schlaf nach Apple Health geschrieben werden.

#### Scenario: Schlaf aus Health
- **GIVEN** Apple Health enthält Schlaf von 23:10 bis 6:45
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** stehen 23:10 und 6:45 in den Zeilen und die Dauer lautet „7 h 35 min“

#### Scenario: Schlaf über Mitternacht
- **GIVEN** der Nutzer wählt Zu Bett 23:30 und Aufgestanden 7:00
- **WHEN** er speichert
- **THEN** werden 450 Minuten gespeichert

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

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern; Gewichtsimport, Workout-Export und Aktivitätsimport fragen getrennt. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung im Check-in und nach Freigabe Tagesaktivität und Workouts.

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

#### Scenario: Gewichtsimport fordert Gewicht-Lesezugriff gesondert an
- **GIVEN** der Nutzer hat den Gewichtsimport für einen Zeitraum noch nicht gestartet
- **WHEN** er den Import ausdrücklich startet
- **THEN** fordert die App den Gewicht-Lesezugriff getrennt an, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert

#### Scenario: Import erst nach Freigabe
- **GIVEN** der Nutzer hat den Import unter „Mehr → Apple Health“ noch nicht freigegeben
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und liest nichts
- **AND** nach „Zugriff erlauben und übernehmen“ fragt sie einmal nur nach Lesezugriff und übernimmt danach bei jedem Öffnen selbst

### Requirement: Gewichtsimport mit Prüfung und Duplikatschutz

Die App MUST auf ausdrückliche Anfrage Gewichtsproben des gewählten Zeitraums mit Einheit, Messzeit und Quelle zur Auswahl anzeigen. Erst ausdrückliche Bestätigung DARF daraus eigene Check-ins mit atomarer Outbox machen. Dieselbe Health-Probe MUST pro Gainer-Konto wiederholbar ohne Duplikat behandelt werden; bestehende Check-ins DÜRFEN nicht still überschrieben werden. Vor Bestätigung MUST die App erklären, dass bestätigte Check-ins in den eigenen Gainer-Server-Sync gelangen.

#### Scenario: Messung prüfen und übernehmen
- **GIVEN** eine gültige Health-Gewichtsprobe und Konto A als aktives Schreibgerät
- **WHEN** A den Import prüft und bestätigt
- **THEN** wird ein eigener Check-in mit korrekt normalisierter Einheit/Datum und genau einer stabilen Mutation erzeugt

#### Scenario: Probe erneut importieren oder Konto wechseln
- **GIVEN** eine bereits importierte Probe von A oder ein bestehender Check-in am gleichen Tag
- **WHEN** ein erneuter Import oder ein Import unter Konto B angefragt wird
- **THEN** wird bei A kein Duplikat angelegt, ein fachlicher Tageskonflikt verlangt eine Entscheidung und B erhält keine Übernahme ohne eigene ausdrückliche Prüfung

#### Scenario: Review abbrechen
- **GIVEN** Health-Werte werden im Review angezeigt
- **WHEN** der Nutzer den Import abbricht
- **THEN** entstehen keine Gainer-Fachdaten und keine Servermutationen und temporäre Auswahlwerte werden verworfen

### Requirement: Expliziter idempotenter Workout-Export

Die App MUST ausschließlich eigene abgeschlossene Workouts nach ausdrücklicher Bestätigung nach Apple Health exportieren. Sie MUST Beginn, Ende und Trainingsart korrekt abbilden, unbekannte Energie-/Pulswerte weglassen und wiederholte Exportversuche anhand einer stabilen Zuordnung ohne Duplikate behandeln. Health-Ausfall DARF Gainer-Speichern oder Sync nicht zurückrollen. Exportierte Health-Einträge DÜRFEN durch Kontoabmeldung nicht pauschal gelöscht werden.

#### Scenario: Export verliert lokale Bestätigung
- **GIVEN** ein Workout wurde nach Health geschrieben, aber die App endet vor lokaler Bestätigung
- **WHEN** derselbe Export erneut angefordert wird
- **THEN** erkennt die App den bereits zugeordneten Export und erstellt kein zweites Workout

#### Scenario: Health-Schreibzugriff fehlt
- **GIVEN** ein abgeschlossenes Gainer-Workout ohne Health-Schreibzugriff
- **WHEN** der Nutzer exportieren möchte
- **THEN** zeigt die App einen fehlgeschlagenen oder nicht erlaubten Export mit Wiederholungsmöglichkeit und behält Workout, Historie und Sync unverändert

### Requirement: Gemeinsamer Health-Dialog im Check-in-Formular

Für das Check-in-Formular MUST das Öffnen oder der Wechsel des Check-in-Datums genau eine Systemanforderung für Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht, Körperfett, fettfreie Masse und Schlaf (schreiben) auslösen. Das Lesen der Übersicht MUST keine Berechtigungsanforderung auslösen. Das Ergebnis DARF NICHT als Zusage eines Lesezugriffs gewertet werden.

#### Scenario: Ein Systemdialog im Check-in-Formular
- **GIVEN** Apple Health ist auf dem Gerät verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet oder im Formular das Datum wechselt
- **THEN** stellt die App genau eine Anforderung für Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht, Körperfett, fettfreie Masse und Schlaf (schreiben)

#### Scenario: Kein Berechtigungsdialog beim Lesen der Übersicht
- **GIVEN** der Nutzer hat noch kein Check-in-Formular geöffnet
- **WHEN** die Übersicht die Schritte für heute liest
- **THEN** erscheint kein Berechtigungsdialog

#### Scenario: Check-in-Formular ohne verfügbares Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet
- **THEN** fordert die App keine Berechtigung an und der Check-in bleibt manuell nutzbar

### Requirement: Gewicht in der Kontoeinheit

Gewichte im Körper-Tab, in der Gewichtskarte, im Kalender und in der Health-Prüfung SHALL in der Gewichtseinheit des Kontos (kg oder lbs) erscheinen, mit höchstens einer Nachkommastelle ohne überflüssige Null. Gespeichert wird weiterhin in kg. Der Check-in- und Ziel-Editor SHALL in der Kontoeinheit starten.

#### Scenario: Konto in lbs
- **GIVEN** die Kontoeinheit ist lbs und ein Check-in hat 80 kg
- **WHEN** der Nutzer den Körper-Tab öffnet
- **THEN** zeigen Heute-Zeile und Verlauf „176,4 lbs“ und nirgends „kg“

#### Scenario: Ganze Zahl
- **GIVEN** die Kontoeinheit ist kg und das Ziel ist 82 kg
- **WHEN** der Körper-Tab das Ziel zeigt
- **THEN** steht dort „82 kg“, nicht „82,0 kg“

### Requirement: Zieldatum und Verlauf direkt bedienbar

Ein gesetztes Zieldatum SHALL im Ziel-Editor über eine sichtbare rote Zeile „Zieldatum entfernen“ entfernbar sein, nicht nur über langes Drücken. Zeilen im Verlauf SHALL den Check-in ihres Tages öffnen. Erfolgreiches Sichern von Check-in oder Ziel SHALL mit Haptik und Ansage bestätigt werden; Fehler im Editor MUST angesagt werden.

#### Scenario: Zieldatum entfernen
- **GIVEN** der Ziel-Editor hat ein Zieldatum
- **WHEN** der Nutzer „Zieldatum entfernen“ tippt
- **THEN** zeigt die Zeile „Kein Datum“ und nach „Sichern“ hat das Ziel kein Zieldatum

#### Scenario: Verlaufszeile antippen
- **GIVEN** der Verlauf zeigt einen Check-in von vor drei Tagen
- **WHEN** der Nutzer die Zeile antippt
- **THEN** öffnet sich der Check-in-Editor dieses Tages mit seinem Gewicht

#### Scenario: Check-in sichern
- **GIVEN** der Check-in-Editor mit gültigem Gewicht
- **WHEN** der Nutzer „Sichern“ tippt und das Speichern gelingt
- **THEN** schließt das Sheet, eine Pille „Check-in gesichert“ erscheint und das Gerät gibt eine leichte Haptik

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

Fehlen einem bestätigten Profilstand Pflichtangaben, SHALL die App die Seite einmal je Konto von selbst als Vollbild mit „Später“ öffnen, nie während eines Trainings, einer Cardio-Einheit oder eines anderen Vollbilds, dann beim nächsten Wechsel zur Übersicht. Danach MUST die Übersicht oben eine einzeilige Karte mit den fehlenden Feldern zeigen. Ein unbekannter Profilstand MUST keine fehlenden Angaben melden.

#### Scenario: Einmal nach der Anmeldung
- **GIVEN** ein Konto mit leerem Profil, der Pull ist abgeschlossen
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

Nach der Freigabe MUST die App bei Start und Rückkehr die Tagessummen von Schritten und aktiver Energie der letzten 35 lokalen Tage bis jetzt lesen und je Tag als `DailyActivityDay` speichern, nur wenn sich ein Wert geändert hat. Ein Tag ohne Probe MUST null bleiben, nie 0, und ein fehlender Wert DARF einen gespeicherten nicht löschen.

#### Scenario: Unveränderter Tag
- **GIVEN** gestern ist mit 9.200 Schritten gespeichert
- **WHEN** Apple Health beim nächsten Öffnen dieselben Werte meldet
- **THEN** speichert die App nichts neu

### Requirement: Tagesaktivität auf dem Server

Der Server MUST je Nutzer und Datum einen Tag mit ganzen Schritten (0–200.000) und aktiver Energie (0–20.000 kcal) halten, Basisversionen prüfen und Nutzer isolieren. Aktive Energie MUST NOT in Kalorienziele oder Vorschläge einfließen; die Schritte zählen für den Aktivitätsvorschlag wie die eines Check-ins, je Tag der höhere Wert.

#### Scenario: Tag ohne Check-in zählt für den Vorschlag
- **GIVEN** 20 Tage Tagesaktivität mit Schritten und keine Check-ins im Fenster
- **WHEN** der Aktivitätsvorschlag berechnet wird
- **THEN** zählen 20 Schritttage und es gibt eine vorgeschlagene Alltagsstufe

### Requirement: Ein Check-in je Datum in der App
Liegen für ein Datum lokal mehrere Check-in-Zeilen vor, etwa weil ein Pull einen nie bestätigten lokalen Check-in nicht übernehmen konnte, MUST die App im Verlauf genau einen Check-in dieses Datums zeigen und Änderungen an genau diese Zeile schreiben. Eine vom Server bestätigte Zeile MUST dabei vor einer unbestätigten gelten.

#### Scenario: Bestätigte Zeile gewinnt
- **GIVEN** für den 12.10. liegen ein unbestätigter lokaler Check-in und ein vom Server bestätigter Check-in vor
- **WHEN** der Nutzer den Verlauf öffnet oder den Check-in des Tages ändert, Schritte, Ruhewerte oder Körperzusammensetzung übernommen werden
- **THEN** zeigt der Verlauf den 12.10. einmal mit den Werten der bestätigten Zeile, und die Änderung geht als Update mit deren Serverversion an die bestätigte Zeile
