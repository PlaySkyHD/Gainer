# training-session Specification

## Purpose
Lebenszyklus und Erfassung eines Krafttrainings in der iPhone-App: starten, Sätze inline erfassen, Vorwerte, Aufwärmhinweis, beenden, bearbeiten, löschen, Tagebuch und der Aufbau der Trainings-Screens.

## Requirements

### Requirement: Leeres Training starten

Das System MUST online wie offline ein leeres Training mit stabiler ID, auf Sekunden gerundeter Startzeit, ohne Endzeit und ohne Übungsblöcke anlegen können. Der Titel SHALL vorbelegt werden und bleibt editierbar.

#### Scenario: Leeres Training offline starten
- **GIVEN** das Gerät ist offline und es existiert kein aktives Training
- **WHEN** der Nutzer „Leeres Training“ wählt
- **THEN** wird sofort lokal ein Training mit stabiler ID, aktueller Startzeit und leerer Übungsliste angelegt und für die Synchronisation vorgemerkt

#### Scenario: Speicherfehler beim Start
- **GIVEN** das lokale Speichern schlägt fehl
- **WHEN** der Nutzer ein Training startet
- **THEN** zeigt die App einen Fehler, es entsteht kein halb angelegtes Training und kein Outbox-Eintrag

### Requirement: Training wiederholen

Der Nutzer SHALL ein früheres Training als Vorlage für ein neues Training verwenden können. Das neue Training übernimmt Titel, Übungsblöcke, Reihenfolge, Superset-Zuordnung und Satztypen, aber keine Satzwerte. Vor dem Start wählt der Nutzer die Vorwertquelle.

#### Scenario: Training wiederholen
- **GIVEN** ein früheres Training „Push“ mit Bankdrücken (1 Aufwärmsatz, 3 normale Sätze)
- **WHEN** der Nutzer „Training wiederholen“ mit der Vorwertquelle „dieses Training“ startet
- **THEN** entsteht ein neues aktives Training „Push“ mit vier leeren Bankdrück-Sätzen gleicher Typen, deren Platzhalter die Werte des früheren Trainings zeigen

#### Scenario: Wiederholtes Training später gelöscht
- **GIVEN** ein Training wurde aus Training X wiederholt
- **WHEN** Training X gelöscht wird
- **THEN** bleibt das neue Training vollständig erhalten und seine Vorwerte fallen auf die Quelle „nach Übung“ zurück

### Requirement: Genau ein aktives Training

Ein Training ohne Endzeit SHALL als aktiv gelten, unabhängig vom Kalendertag. Das System MUST höchstens ein aktives Training pro Nutzer zulassen und beim Versuch eines zweiten Starts das bestehende anbieten.

#### Scenario: Zweites Training starten
- **GIVEN** ein Training ohne Endzeit existiert
- **WHEN** der Nutzer ein weiteres Training starten möchte
- **THEN** bietet die App an, das aktive Training fortzusetzen oder es zuerst zu beenden, und legt kein zweites aktives Training an

#### Scenario: Training über Mitternacht
- **GIVEN** ein um 23:30 gestartetes Training ohne Endzeit
- **WHEN** der Nutzer die App um 00:15 öffnet
- **THEN** wird dasselbe Training weiterhin als aktiv mit fortlaufender Trainingszeit angezeigt

### Requirement: Aktive Session minimieren statt pausieren

Eine aktive Session MUST keine Pausenfunktion besitzen. Der Nutzer SHALL sie minimieren können; die App zeigt dann eine kompakte Leiste mit Titel, Trainingszeit seit Start und dem nächsten offenen Satz, über die das Training wieder geöffnet wird. Der nächste offene Satz ist der erste nicht erfasste Satz der ersten unvollständigen Übung („Kniebeuge · Satz 2 von 3“); sind alle Sätze erfasst, entfällt diese Zeile.

#### Scenario: Minimieren und andere Bereiche nutzen
- **GIVEN** ein aktives Training ist geöffnet
- **WHEN** der Nutzer es minimiert und ein historisches Training ansieht
- **THEN** bleibt das aktive Training unverändert aktiv, die kompakte Leiste zeigt die weiterlaufende Trainingszeit und ein Tipp darauf öffnet es wieder

#### Scenario: App-Neustart während aktiver Session
- **GIVEN** ein aktives Training ist lokal gespeichert
- **WHEN** die App beendet und neu gestartet wird
- **THEN** wird das Training mit seinem zuletzt gespeicherten Stand und der aus der Startzeit berechneten Trainingszeit wiederhergestellt

#### Scenario: Nächster Satz in der Leiste
- **GIVEN** im Training „Ganzkörper A“ ist Satz 1 von 3 der Kniebeuge erfasst
- **WHEN** der Nutzer das Training minimiert
- **THEN** zeigt die Leiste „Ganzkörper A“, „Kniebeuge · Satz 2 von 3“ und die Trainingszeit

#### Scenario: Alle Sätze erfasst
- **GIVEN** alle Sätze des Trainings sind erfasst
- **WHEN** der Nutzer das Training minimiert
- **THEN** zeigt die Leiste Titel und Trainingszeit ohne Zeile für den nächsten Satz

### Requirement: Training beenden mit Fehlwerte-Dialog

Beim Beenden MUST das System prüfen, ob Sätze fehlende Pflichtwerte haben. Gibt es solche Sätze, SHALL ein Dialog „Training beenden?“ mit dem kurzen Text „n Sätze sind noch offen.“ (bzw. „1 Satz ist noch offen.“) erscheinen, ohne Liste je Übung. Er bietet „Mit Vorwerten beenden“ (tonal, kein Signal; Werte vom letzten Mal, nie Vorschläge), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ zum Abbrechen an. Ohne fehlende Werte wird direkt beendet.

#### Scenario: Vorwerte übernehmen
- **GIVEN** ein Satz ohne Wiederholungen und mit vorhandenem Vorwert 100 kg × 8
- **WHEN** der Nutzer beendet und „Mit Vorwerten beenden“ wählt
- **THEN** werden nur die leeren Felder mit 100 kg beziehungsweise 8 gefüllt, bereits eingetragene Werte bleiben unverändert und die Endzeit wird gesetzt

#### Scenario: Vorwert fehlt bei Übernahme
- **GIVEN** ein leerer Satz ohne passenden Vorwert
- **WHEN** der Nutzer „Mit Vorwerten beenden“ wählt
- **THEN** bleiben dessen Felder leer und es wird weder 0 noch ein geschätzter Wert eingesetzt

#### Scenario: Trotzdem beenden
- **GIVEN** Sätze mit fehlenden Werten
- **WHEN** der Nutzer „Ohne Werte beenden“ wählt
- **THEN** wird die Endzeit gesetzt und die fehlenden Werte bleiben leer

#### Scenario: Weitertrainieren
- **GIVEN** der Fehlwerte-Dialog ist offen
- **WHEN** der Nutzer „Weitertrainieren“ wählt
- **THEN** bleibt das Training ohne Endzeit aktiv und unverändert

#### Scenario: Offene Sätze je Übung
- **GIVEN** Kniebeuge mit offenem Satz 3 und Rudern mit drei leeren Sätzen
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** zeigt der Dialog „Training beenden?“ und „4 Sätze sind noch offen.“ ohne Liste je Übung und die Aktionen „Mit Vorwerten beenden“ (tonal), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ (Abbrechen)

#### Scenario: Fehlwerte-Dialog bei großer Schrift
- **GIVEN** Textgröße 2 und fünf Übungen mit langen Namen und je drei offenen Sätzen
- **WHEN** der Fehlwerte-Dialog erscheint
- **THEN** sind Frage, Text und alle drei Aktionen ohne Scrollen vollständig lesbar, und keine Knopfbeschriftung bricht mitten im Wort um

#### Scenario: Beenden bei aktivem Vorschlag
- **GIVEN** Bankdrücken zeigt den Vorschlag 92,5 × 6 in drei leeren Sätzen, die letzte Einheit war 3 × 12 bei 90 kg
- **WHEN** der Nutzer beendet und „Mit Vorwerten beenden“ wählt
- **THEN** speichern die drei Sätze je 90 kg × 12, nicht 92,5 kg × 6

### Requirement: Trainingszusammenfassung

Nach dem Beenden SHALL die App eine Zusammenfassung mit Dauer, Anzahl erfasster Sätze, Wiederholungen, Volumen und dem besten Satz je Übung anzeigen und neu erreichte persönliche Rekorde hervorheben.

#### Scenario: Zusammenfassung nach Abschluss
- **GIVEN** ein Training mit einem erfassten Satz 20 kg × 6 einer Kraftübung ohne Körpergewichtsanteil
- **WHEN** der Nutzer das Training beendet
- **THEN** zeigt die Zusammenfassung 1 Satz, 6 Wiederholungen, 120 kg Volumen und 20 kg × 6 als besten Satz

### Requirement: Trainingsmetadaten

Ein Training SHALL Titel, Trainingsnotiz sowie Start- und Endzeit besitzen, die jederzeit bearbeitet werden können. Die Endzeit MUST nach der Startzeit liegen. Ein Training speichert kein eigenes Körpergewicht; maßgeblich ist das Körpergewicht aus den täglichen Check-ins (siehe `training-statistics`).

#### Scenario: Ungültige Endzeit
- **GIVEN** ein abgeschlossenes Training mit Start 18:00
- **WHEN** der Nutzer die Endzeit auf 17:30 setzt
- **THEN** wird die Änderung mit einem Feldfehler abgelehnt und der vorherige Stand bleibt erhalten

#### Scenario: Kein Körpergewichtsfeld im Training
- **GIVEN** ein aktives oder historisches Training
- **WHEN** der Nutzer den Trainingskopf öffnet
- **THEN** zeigt er Titel, Startzeit, Endzeit und Notiz, aber kein Eingabefeld für das Körpergewicht

### Requirement: Historische Trainings bearbeiten

Das System MUST abgeschlossene Trainings im Tagebuch genauso bearbeitbar machen wie aktive: Metadaten, Übungsblöcke und Sätze. Änderungen SHALL Vorwerte, Kennzahlen und Rekorde bei der nächsten Berechnung beeinflussen.

#### Scenario: Satz in abgeschlossenem Training ändern
- **GIVEN** ein abgeschlossenes Training mit dem Satz 100 kg × 8
- **WHEN** der Nutzer ihn auf 100 kg × 10 ändert
- **THEN** wird die Änderung lokal gespeichert, synchronisiert und der Übungsverlauf zeigt 100 kg × 10

#### Scenario: Stammdatenänderung wirkt nicht rückwirkend
- **GIVEN** ein abgeschlossenes Training mit der Übung „Bankdrücken“ und dem Plan „Push“
- **WHEN** der Nutzer später die Übung umbenennt oder den Plan ändert
- **THEN** zeigt das historische Training weiterhin den gespeicherten Übungsnamen und seine eigenen Blöcke und Sätze

### Requirement: Training löschen

Der Nutzer SHALL jedes eigene Training nach Bestätigung löschen können. Ein gelöschtes Training MUST sofort aus Tagebuch, Vorwerten, Kennzahlen und Rekorden verschwinden, zählt nicht mehr als Erfüllung eines geplanten Trainings und als Löschung synchronisiert werden.

#### Scenario: Training offline löschen
- **GIVEN** ein abgeschlossenes Training und keine Netzverbindung
- **WHEN** der Nutzer das Löschen bestätigt
- **THEN** verschwindet es sofort aus dem Tagebuch und die Löschung wird nach Wiederverbindung genau einmal synchronisiert

#### Scenario: Aktives Training löschen
- **GIVEN** ein aktives Training mit erfassten Sätzen
- **WHEN** der Nutzer es löscht
- **THEN** existiert danach kein aktives Training mehr und Pausentimer sowie Live Activity werden beendet

### Requirement: Tagebuch

Die App SHALL alle nicht gelöschten Trainings im Tagebuch nach Startzeit absteigend, gruppiert nach Monat mit Anzahl der Trainings, anzeigen. Jeder Eintrag zeigt Datum, Titel, Dauer und die Übungen mit Satzanzahl.

#### Scenario: Monatsgruppen
- **GIVEN** zwei Trainings im Oktober und eines im September
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** erscheinen die Oktober-Trainings neuestes zuerst unter „Oktober“ mit Anzahl 2, danach September mit Anzahl 1

### Requirement: Nutzerisolierte Trainings

Das System MUST Trainings, Übungsblöcke und Sätze ausschließlich dem authentifizierten Nutzer zuordnen und Zugriffe auf fremde Trainings-IDs ohne Datenoffenlegung ablehnen.

#### Scenario: Fremdes Training adressieren
- **GIVEN** Nutzer A kennt die Trainings-ID von Nutzer B
- **WHEN** Nutzer A diese ID in einer Sync-Mutation zum Bearbeiten oder Löschen verwendet
- **THEN** lehnt das Backend die Mutation ohne Offenlegung von Inhalten ab und das Training von B bleibt unverändert

#### Scenario: Wiederholte Sync-Mutation
- **GIVEN** eine Trainingsänderung wurde bereits erfolgreich verarbeitet
- **WHEN** der Client sie nach einem Netzwerkabbruch mit derselben Mutations-ID erneut sendet
- **THEN** antwortet das Backend mit dem bereits gespeicherten Ergebnis und es entsteht keine doppelte Wirkung

### Requirement: Übungsblöcke hinzufügen

Der Nutzer SHALL einem Training eine oder mehrere eigene oder Basis-Übungen hinzufügen können. Jede Übung wird als eigener Block mit Übungsname-Snapshot und einem leeren normalen Satz angehängt. Werden mehrere Übungen als Superset gewählt, erhalten ihre Blöcke dieselbe neue Superset-ID.

#### Scenario: Einzelne Übung hinzufügen
- **GIVEN** ein aktives Training mit einem Block
- **WHEN** der Nutzer „Kniebeuge“ hinzufügt
- **THEN** erscheint am Ende ein Kniebeuge-Block mit einem leeren normalen Satz und ohne Superset-ID

#### Scenario: Superset hinzufügen
- **GIVEN** ein aktives Training
- **WHEN** der Nutzer „Bizepscurl“ und „Trizepsdrücken“ gemeinsam als Superset hinzufügt
- **THEN** entstehen zwei benachbarte Blöcke mit derselben neuen Superset-ID, die als Gruppe A/B dargestellt werden

#### Scenario: Archivierte oder fremde Übung
- **GIVEN** eine archivierte eigene Übung oder die ID einer fremden Übung
- **WHEN** sie einem Training hinzugefügt werden soll
- **THEN** wird sie in der Auswahl nicht angeboten beziehungsweise vom Backend ohne Datenoffenlegung abgelehnt

### Requirement: Superset-Gruppierung

Das System MUST nur unmittelbar benachbarte Blöcke mit gleicher, nicht leerer Superset-ID als eine Gruppe darstellen. Positionen innerhalb einer Gruppe SHALL mit A bis Z beschriftet werden. Der Nutzer kann einen Block aus einem Superset lösen oder mit dem Nachbarblock verbinden.

#### Scenario: Unterbrochene Superset-ID
- **GIVEN** Blöcke A (Superset x), B (Superset y), C (Superset x)
- **WHEN** die Gruppen berechnet werden
- **THEN** entstehen drei separate Gruppen

### Requirement: Inline-Satzerfassung ohne Abschluss-Klick

Gewicht und Wiederholungen SHALL direkt in der Satzzeile über eine numerische Tastatur erfasst werden; Komma und Punkt gelten als Dezimaltrennzeichen. Jede gültige Eingabe MUST sofort lokal gespeichert werden. Ein separater Abschluss-Klick je Satz existiert nicht; als erfasst gilt ein getippter Satz mit dem Abschluss der Eingabe, etwa „weiter“ oder „fertig“.

#### Scenario: Satz eintragen
- **GIVEN** ein leerer normaler Satz einer Kraftübung
- **WHEN** der Nutzer „102,5“ ins Gewichtsfeld und „8“ ins Wiederholungsfeld tippt und das Feld verlässt
- **THEN** ist der Satz mit 102,5 kg × 8 lokal gespeichert, für den Sync vorgemerkt und gilt als erfasst

#### Scenario: Ungültige Eingabe
- **GIVEN** eine Satzzeile
- **WHEN** der Nutzer ein negatives Gewicht oder eine nicht ganzzahlige Wiederholungszahl eingibt
- **THEN** wird das Feld als fehlerhaft markiert, der zuletzt gültige Wert bleibt gespeichert und es entsteht keine Outbox-Mutation mit dem ungültigen Wert

#### Scenario: Prozessabbruch nach Eingabe
- **GIVEN** der Nutzer hat 8 Wiederholungen eingetragen und die App bestätigt die Speicherung
- **WHEN** das Betriebssystem die App sofort danach beendet
- **THEN** ist der Wert nach dem Neustart vorhanden

### Requirement: Erfassungsregel je Übungstyp

Ein Satz MUST als erfasst gelten, wenn alle Pflichtfelder seines Übungstyps gesetzt sind: Kraft und assistiert benötigen Gewicht und Wiederholungen, Körpergewicht mit Zusatzlast nur Wiederholungen, reines Körpergewicht nur Wiederholungen, auf Zeit und auf Zeit mit Gewicht die Dauer, Tragen Gewicht und Strecke oder Dauer. Eine Übung gilt als vollständig, wenn alle ihre Sätze erfasst sind.

#### Scenario: Übung vollständig
- **GIVEN** eine Kraftübung mit drei Sätzen, von denen zwei Gewicht und Wiederholungen enthalten
- **WHEN** der Nutzer auch im dritten Satz beide Werte einträgt
- **THEN** wird die Übung als vollständig dargestellt

#### Scenario: Blasse Vorwerte zählen nicht
- **GIVEN** ein Satz, der nur blasse Vorwerte als Platzhalter zeigt
- **WHEN** die Vollständigkeit geprüft wird
- **THEN** gilt der Satz als nicht erfasst

#### Scenario: Klimmzug ohne Zusatzgewicht
- **GIVEN** eine Übung vom Typ Körpergewicht mit Zusatzlast
- **WHEN** der Nutzer nur 10 Wiederholungen ohne Gewicht einträgt
- **THEN** gilt der Satz als erfasst mit Zusatzgewicht 0

#### Scenario: Tragen ohne Strecke
- **GIVEN** ein Satz Farmer's Walk mit 32 kg ohne Strecke und Dauer
- **WHEN** der Nutzer 45 Sekunden einträgt
- **THEN** gilt der Satz als erfasst, und das leere Feld „Meter“ ändert daran nichts

### Requirement: Satztypen und Nummerierung

Ein Satz SHALL genau einen Typ besitzen: normal, Aufwärmsatz oder Dropsatz. Nur normale Sätze werden fortlaufend nummeriert; Aufwärmsätze werden mit „W“ und Dropsätze mit „D“ gekennzeichnet. Unbekannte Typen aus dem Sync MUST als normal interpretiert werden.

#### Scenario: Nummerierung
- **GIVEN** die Satzfolge Aufwärmsatz, normal, Dropsatz, normal
- **WHEN** die Satzbeschriftungen berechnet werden
- **THEN** lauten sie W, 1, D, 2

### Requirement: Sätze hinzufügen, kopieren, entfernen und umordnen

Der Nutzer SHALL Sätze hinzufügen, einen Satz duplizieren, Sätze entfernen und Sätze innerhalb eines Blocks umordnen können. Ein neuer Satz übernimmt den Typ des vorherigen Satzes. Ein Duplikat erhält eine neue ID und die Werte des Originals direkt dahinter. Ein Satz mit Werten oder Notiz MUST erst nach einer Rückfrage mit roter Aktion „Entfernen“ entfernt werden, ein leerer sofort; jedes Entfernen SHALL Lösch-Haptik und die Ansage „Satz N entfernt“ auslösen.

#### Scenario: Satz duplizieren
- **GIVEN** ein Satz 50 kg × 10
- **WHEN** der Nutzer ihn dupliziert
- **THEN** folgt direkt dahinter ein neuer Satz mit eigener ID und 50 kg × 10

#### Scenario: Letzten Satz entfernen
- **GIVEN** ein Block mit genau einem Satz
- **WHEN** der Nutzer diesen Satz entfernt
- **THEN** bleibt der Block ohne Sätze bestehen und kann über „Satz hinzufügen“ wieder befüllt werden

#### Scenario: Satz mit Werten entfernen
- **GIVEN** Satz 2 ist mit 60 kg × 8 eingetragen
- **WHEN** der Nutzer im Satzmenü „Entfernen“ wählt
- **THEN** fragt ein Dialog „Satz 2 entfernen?“, und erst nach „Entfernen“ verschwindet der Satz mit Lösch-Haptik und der Ansage „Satz 2 entfernt“

### Requirement: Übungen umordnen, ersetzen und entfernen

Der Nutzer SHALL Blöcke in einer eigenen Ansicht per Ziehgriff umordnen und dort entfernen können. Über das Blockmenü kann eine Übung durch eine andere ersetzt werden; erfasste Satzwerte bleiben dabei erhalten. Misst die neue Übung anders oder läuft sie „auf Zeit“ ohne Gewicht, MUST wegfallen, was sie nicht erfasst. Die Auswahl beim Ersetzen folgt „Alternativen beim Ersetzen“. Nach dem Tausch bestätigt die App „Ersetzt durch …“.

#### Scenario: Reihenfolge ändern
- **GIVEN** die Blöcke Bankdrücken, Rudern, Kniebeuge
- **WHEN** der Nutzer Kniebeuge an die erste Position zieht und bestätigt
- **THEN** lautet die gespeicherte Reihenfolge Kniebeuge, Bankdrücken, Rudern

#### Scenario: Übung ersetzen
- **GIVEN** ein Block „Langhantel-Bankdrücken“ mit zwei erfassten Sätzen
- **WHEN** der Nutzer die Übung durch „Kurzhantel-Bankdrücken“ ersetzt
- **THEN** zeigt der Block die neue Übung mit denselben zwei Satzwerten und die Vorwerte beziehen sich auf die neue Übung

#### Scenario: Durch eine Übung auf Zeit ersetzen
- **GIVEN** ein Block „Beinheben“ mit einem Satz 10 kg × 12
- **WHEN** der Nutzer die Übung durch „Unterarmstütz (Plank)“ ersetzt
- **THEN** ist der Satz leer und verlangt Sekunden

### Requirement: Übungen im laufenden Training zusammenführen
Führt der Nutzer im laufenden Training Übungen zusammen, MUST der offene Trainingsscreen Training und Vorwerte sofort zum neuen Stand zeigen und spätere Eingaben unter der Zielübung speichern. Uhr und Live-Aktivität MUST dieselben Vorwerte nennen.

#### Scenario: Übung mit Vorwerten der Zielübung
- **GIVEN** ein laufendes Training mit Übung A und ein jüngeres früheres Training mit Übung B
- **WHEN** der Nutzer A aus dem Trainingsscreen in B zusammenführt
- **THEN** zeigen Trainingsscreen, Uhr und Live-Aktivität die Vorwerte von B
- **AND** eine spätere Eingabe steht unter B

#### Scenario: Ungespeicherte Eingabe beim Zusammenführen
- **GIVEN** das Speichern einer Eingabe unter A ist gescheitert
- **WHEN** der Nutzer A in B zusammenführt
- **THEN** bleibt die Eingabe erhalten und wird unter B gespeichert

### Requirement: Notizen auf mehreren Ebenen

Das System MUST Notizen getrennt je Training, je Übungsblock und je Satz speichern. Eine Übungsstammnotiz aus dem Katalog SHALL im Block nur lesend angezeigt werden.

#### Scenario: Blocknotiz bleibt lokal
- **GIVEN** eine Übung mit Stammnotiz „Griff schulterbreit“
- **WHEN** der Nutzer im Training die Blocknotiz „Schulter zwickt“ einträgt
- **THEN** ändert sich nur die Blocknotiz dieses Trainings, nicht die Stammnotiz der Übung

### Requirement: Optionales RIR

RIR je Satz SHALL nur angezeigt werden, wenn der Nutzer es in den Trainingseinstellungen aktiviert; Standard ist aus. RIR MUST zwischen 0 und 10 liegen und ist nie Pflichtfeld. Bereits gespeicherte RIR-Werte bleiben beim Ausblenden erhalten.

#### Scenario: RIR ausgeblendet
- **GIVEN** die RIR-Einstellung ist aus und ein Satz besitzt RIR 2
- **WHEN** der Nutzer das Training öffnet
- **THEN** wird keine RIR-Spalte angezeigt und der Wert 2 bleibt gespeichert

### Requirement: Gewichtseinheit

Der Nutzer SHALL kg oder lbs als Anzeigeeinheit unter „Persönliche Daten“ wählen; Training und Check-in MUST sie aus dem Profil lesen, ohne Wahl gilt kg. Die Trainingsmenüs SHALL die Einheit nur zeigen und auf die Seite verweisen. Gewichte MUST kanonisch in kg gespeichert und mit dem Faktor 2,20462 umgerechnet werden. Eingaben gelten in der aktuell gewählten Einheit.

#### Scenario: Eingabe in lbs
- **GIVEN** die Anzeigeeinheit ist lbs
- **WHEN** der Nutzer 225 eingibt
- **THEN** werden etwa 102,06 kg gespeichert und weiterhin 225 lbs angezeigt

#### Scenario: Einheit auf der Seite ändern
- **GIVEN** ein offenes Training in kg
- **WHEN** der Nutzer im Menü „Gewichtseinheit: kg“ tippt und auf „Persönliche Daten“ lbs wählt
- **THEN** zeigen Training und Check-in danach lbs

### Requirement: Vorwerte als Platzhalter

Leere Gewichts- und Wiederholungsfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle, bei „Vorschlag als Vorwert“ den Vorschlag, als Platzhalter zeigen, in jedem offenen Satz in Geist Mono Regular und Platzhalterfarbe; unter dem aktuellen Satz steht „zuletzt 95 × 8“ vom letzten Mal. Platzhalter MUST NOT gespeichert werden, bis der Nutzer sie einträgt, den Haken tippt oder sie beim Beenden übernimmt; „Ohne Werte beenden“ verwirft sie.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigt Satz 1 die Vorschläge 100 × 8 und Satz 2 die Vorschläge 100 × 7, beide normal in Platzhalterfarbe, unter Satz 1 steht „zuletzt 100 × 8“, und die gespeicherten Werte beider Sätze bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** der aktuelle Satz zeigt die Vorschläge 100 × 8
- **WHEN** der Nutzer auf das Statusfeld rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert, und der nächste offene Satz wird zum aktuellen Satz, dessen Vorschläge weiterhin normal in Platzhalterfarbe stehen

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer, es steht kein „zuletzt …“ und kein „Vorschlag“ darunter und das Statusfeld ist nicht tippbar

#### Scenario: Beenden verwirft den Entwurf
- **GIVEN** der einzige offene Satz zeigt die Vorschläge 95 × 8 und nichts ist eingetragen
- **WHEN** der Nutzer „Beenden“ und im Fehlwerte-Dialog „Ohne Werte beenden“ tippt
- **THEN** zählt der Dialog den Satz mit „1 Satz ist noch offen.“, und nach dem Beenden bleiben Gewicht und Wiederholungen des Satzes leer

#### Scenario: Fußzeile bei aktivem Vorschlag
- **GIVEN** die letzte Einheit war 90 kg × 12, und der aktuelle Satz zeigt den Vorschlag 92,5 × 6
- **WHEN** der Satz angezeigt wird
- **THEN** steht darunter weiterhin „zuletzt 90 × 12“

### Requirement: Vorwertquelle

Jedes Training SHALL eine Vorwertquelle besitzen: „nach Übung“ (Standard), „nach Training“ oder „nach Plan“ (nur bei Trainings aus einem Plan). Die Suche MUST nur nicht gelöschte eigene Trainings mit Start vor dem aktuellen Training berücksichtigen, neuestes zuerst, und bei Kraftübungen nur Blöcke mit mindestens einem Satz mit Wiederholungen größer 0.

#### Scenario: Nach Plan mit Fallback
- **GIVEN** ein aus Plan „Push“ gestartetes Training mit Quelle „nach Plan“ und keine frühere Einheit von „Push“ mit Seitheben
- **WHEN** Vorwerte für Seitheben ermittelt werden
- **THEN** stammen sie aus dem jüngsten geeigneten Training mit Seitheben unabhängig vom Plan

#### Scenario: Leere Blöcke überspringen
- **GIVEN** das jüngste Training mit Kniebeuge enthält nur leere Sätze und das davor 120 kg × 5
- **WHEN** Vorwerte nach Übung ermittelt werden
- **THEN** zeigt der Platzhalter 120 × 5

#### Scenario: Fremde Daten
- **GIVEN** Nutzer B hat dieselbe Basisübung trainiert, Nutzer A nie
- **WHEN** Nutzer A Vorwerte abruft
- **THEN** werden keine Werte von Nutzer B angezeigt

### Requirement: Übungsverlauf im Training

Aus einem Block heraus SHALL der Nutzer den Verlauf der Übung öffnen können: frühere Trainings mit ihren erfassten Sätzen, neuestes zuerst. Vollständig leere Sätze werden ausgeblendet.

#### Scenario: Verlauf aus dem Block
- **GIVEN** zwei frühere Trainings mit Rudern, davon eines mit einem leeren und einem Satz 60 kg × 10
- **WHEN** der Nutzer im Rudern-Block den Verlauf öffnet
- **THEN** erscheinen beide Trainings neuestes zuerst und nur der Satz 60 kg × 10 wird für das betreffende Training angezeigt

### Requirement: Aufwärmhinweis anzeigen

Im aktiven Training SHALL jede Übung mit einem Vorwert-Gewicht für den ersten Arbeitssatz einen Aufwärmhinweis mit den gerundeten Gewichten der Aufwärmstufen zeigen. Ohne Vorwert-Gewicht, bei abgeschaltetem Hinweis oder bereits erfassten Aufwärmsätzen MUST der Hinweis fehlen. Bei assistierten Übungen MUST der Hinweis immer fehlen, weil das Gewicht dort die Unterstützung ist und Aufwärmstufen schwerer als der Arbeitssatz wären. Der Hinweis MUST NOT gespeichert werden.

#### Scenario: Standardstufen
- **GIVEN** Standardstufen 50 % und 80 %, Rundung 2,5 kg und ein Vorwert von 80 kg im ersten Arbeitssatz
- **WHEN** die Übung im aktiven Training erscheint
- **THEN** zeigt sie „Aufwärmen 40 kg · 65 kg“

#### Scenario: Kein Vorwert
- **GIVEN** eine Übung ohne bisheriges Gewicht
- **WHEN** sie im aktiven Training erscheint
- **THEN** gibt es keinen Aufwärmhinweis

#### Scenario: Assistierte Übung
- **GIVEN** eine assistierte Übung mit einem Vorwert von 40 kg Unterstützung
- **WHEN** sie im aktiven Training erscheint
- **THEN** gibt es keinen Aufwärmhinweis und kein „Als Aufwärmsätze eintragen“

### Requirement: Einstellungen global und pro Übung

Der Nutzer SHALL den Hinweis global ein- und ausschalten, Standardstufen mit optionalen Wiederholungen festlegen und die Anzeige der Wiederholungen schalten können. Pro Übung SHALL er eigene Stufen und eine eigene Rundung setzen oder den Hinweis abschalten können. Standard MUST „Hinweis an, Wiederholungen aus, 50 % und 80 %, Rundung 2,5 kg“ sein.

#### Scenario: Übung abgeschaltet
- **GIVEN** der Hinweis ist global an, für „Bizepscurls“ aber aus
- **WHEN** „Bizepscurls“ im aktiven Training erscheint
- **THEN** fehlt dort der Hinweis, bei anderen Übungen bleibt er

#### Scenario: Wiederholungen anzeigen
- **GIVEN** Stufen 50 % × 8 und 80 % × 3, „Wiederholungen anzeigen“ ist an, Vorwert 100 kg
- **WHEN** die Übung erscheint
- **THEN** zeigt der Hinweis „50 kg × 8 · 80 kg × 3“

### Requirement: Als Aufwärmsätze eintragen

Ein Tipp auf den Hinweis SHALL anbieten, die Stufen als erfasste Aufwärmsätze vor dem ersten Arbeitssatz anzulegen.

#### Scenario: Eintragen
- **GIVEN** der Hinweis „40 kg · 65 kg“
- **WHEN** der Nutzer ihn antippt und „Als Aufwärmsätze eintragen“ wählt
- **THEN** stehen zwei Aufwärmsätze mit 40 kg und 65 kg vor dem ersten Arbeitssatz und der Hinweis verschwindet

### Requirement: Tagebuchansicht

Das Tagebuch SHALL unter einem großen Titel je Monat eine Kopfzeile mit Monat links und Trainingsanzahl rechts zeigen. Jedes Training ist eine Zeile in einer Monatskarte mit Datums-Badge (Wochentag klein, Tag groß) links, Titel und Dauer in Minuten rechts sowie darunter je Übung „<Satzanzahl>x <Übungsname>“. Oben stehen „Bearbeiten“ und „+“.

#### Scenario: Trainingszeile
- **GIVEN** ein Training „Legs 2“ am Donnerstag, 15. Oktober, mit 129 Minuten Dauer, 2 Sätzen Beinbeuger und 3 Sätzen Beinstrecker
- **WHEN** das Tagebuch angezeigt wird
- **THEN** zeigt die Zeile „Do 15“, „Legs 2“, „129 min“, „2x Beinbeuger“ und „3x Beinstrecker“

#### Scenario: Wischen zum Löschen
- **GIVEN** eine Trainingszeile im Tagebuch
- **WHEN** der Nutzer sie nach links wischt
- **THEN** erscheint eine rote Löschaktion, die erst nach Bestätigung löscht

### Requirement: Kopf des Trainingsscreens

Ein aktives Training SHALL oben links die Werkzeugtaste Minimieren (⌄), daneben die Laufzeit in Akzenttext und rechts Timer, Menü und die tonale Kopftaste „Beenden“ zeigen, alle auf dem 16-pt-Rand. Sein Menü „…“ beginnt mit „Startzeit ändern“ und „Notiz“. Die Signalfläche MUST der Aktion des Moments gehören („Pause starten“ bzw. Pausenleiste), nicht dem Ausgang. Ein Tipp auf den großen Titel im Inhalt ändert ihn. Ein historisches Training zeigt Schließen (X), Titel mit Datum und das Menü.

#### Scenario: Historisches Training öffnen
- **GIVEN** ein abgeschlossenes Training vom 15. Oktober
- **WHEN** der Nutzer es im Tagebuch öffnet
- **THEN** zeigt der Kopf die Werkzeugtaste Schließen, den Titel mit „Do. 15.10.“ und das Menü, aber keine Taste „Beenden“

#### Scenario: Kopf eines gerade gestarteten Trainings
- **GIVEN** ein aktives Training wurde gerade gestartet
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf „0:00“ und „Beenden“ als tonale Taste ohne Signalfläche

#### Scenario: Startzeit über das Menü ändern
- **GIVEN** ein laufendes Training
- **WHEN** der Nutzer „…“ und dann „Startzeit ändern“ tippt
- **THEN** öffnet sich das Sheet „Startzeit“ mit „Datum“ und „Uhrzeit“, und über den Übungen stehen keine Meta-Chips

#### Scenario: Laufzeit in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und ein laufendes Training
- **WHEN** der Trainingsscreen erscheint
- **THEN** steht die Laufzeit im Kopf in Akzenttext (Mint), in Graphit hell in Textfarbe

### Requirement: Metadatenkarte

Unter dem Titel eines beendeten Trainings SHALL eine Reihe Meta-Chips stehen: „Start 18:53“ und „Ende 19:40“ mit Uhr und „Notiz“ mit Sprechblase; sie öffnen die vorhandenen Editoren. Im laufenden Training stehen Startzeit und Notiz im Menü „…“, eine vorhandene Notiz als Zeile unter dem Titel. Antippen einer Zeit öffnet ein Sheet mit den Zeilen „Datum“ und „Uhrzeit“, deren Kalender bzw. Uhrzeit unter der Zeile aufklappt; „Fertig“ übernimmt.

#### Scenario: Startzeit ändern
- **GIVEN** die Meta-Chips eines beendeten Trainings mit „Start 18:53“
- **WHEN** der Nutzer „Start 18:53“ antippt, unter „Uhrzeit“ eine neue Zeit wählt und „Fertig“ tippt
- **THEN** zeigt der Chip den neuen Wert und die Trainingsdauer im Tagebuch passt sich an

#### Scenario: Notiz im laufenden Training
- **GIVEN** ein laufendes Training ohne Notiz
- **WHEN** der Nutzer über „…“ und „Notiz“ den Text „Knie warm“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz gespeichert und steht als Zeile unter dem Titel; ein Tipp darauf öffnet sie wieder

### Requirement: Übungskarte

Jeder Übungsblock SHALL eine Karte sein mit Name, Stammnotiz in kleinem Sekundärtext, „…“-Menü (Verlauf, Graph, Rekorde), Spaltenüberschrift, Satzzeilen und am Ende den gleichrangigen Zeilenaktionen „+ Satz hinzufügen“ und „Übungsnotiz“ (Sprechblase, 500). „Übungsnotiz“ öffnet die Notiz der Übung für dieses Training; eine vorhandene steht unter dem Namen und öffnet sich per Tipp. Passen beide nicht nebeneinander, steht „Übungsnotiz“ darunter. Supersets bilden eine Gruppe mit A/B.

#### Scenario: Fußzeilenaktionen
- **GIVEN** eine Übungskarte „Beinbeuger“
- **WHEN** der Nutzer ihr „…“-Menü öffnet und „Rekorde“ wählt
- **THEN** öffnen sich die persönlichen Rekorde von „Beinbeuger“ in einem Sheet

#### Scenario: Notiz zur Übung ohne Umweg
- **GIVEN** eine Übungskarte „Bankdrücken“ ohne Notiz auf 390 pt
- **WHEN** der Nutzer rechts neben „Satz hinzufügen“ „Übungsnotiz“ tippt, „Schulter zwickt“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz nur für dieses Training gespeichert und steht unter „Bankdrücken“; ein Tipp darauf öffnet sie wieder, die Stammnotiz des Katalogs bleibt unverändert

#### Scenario: Notiz-Aktion bei großer Schrift
- **GIVEN** dieselbe Karte auf 320 pt bei Textgröße 1,3 oder 2,0
- **WHEN** das Training angezeigt wird
- **THEN** steht „Übungsnotiz“ unter „Satz hinzufügen“, und nichts läuft über

### Requirement: Satzzeile

Über den Sätzen einer Übung SHALL einmal die Spaltenköpfe „Satz“, „Kg“, „Wdh.“ (und „RIR“) als Kennungen stehen. Eine Satzzeile zeigt links die Satznummer als Pull-down-Taste (Feld mit Ziffer und Menüpfeil; beim aktuellen Satz 1,5-pt-Rahmen und Ziffer in Textfarbe, ohne Signal), dann die Eingabefelder und rechts das Statusfeld (40 pt). Eine Satznotiz steht nur, wenn es eine gibt, unter der Zeile. Spalten richten sich nach dem Übungstyp.

#### Scenario: Zeile mit Vorwert und Eintrag
- **GIVEN** Satz 1 ist mit 20 kg × 6 eingetragen, Satz 2 ist der aktuelle und Satz 3 zeigt den Vorwert 15 × 7
- **WHEN** die Übungskarte angezeigt wird
- **THEN** erscheinen 20 und 6 halbfett in Primärtext ohne Feldfläche, 15 und 7 in Satz 3 normal in Platzhalterfarbe, und die Kennungen Kg und Wdh. stehen nur einmal über den Sätzen

#### Scenario: Reines Körpergewicht
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** ihre Satzzeile angezeigt wird
- **THEN** fehlt die Spalte „Kg“ und „Wdh.“ rückt nach links

#### Scenario: Aktuelle Satznummer ohne Signal
- **GIVEN** eine Übung mit fünf Sätzen, von denen vier erledigt sind, und keine Pause läuft
- **WHEN** das Training angezeigt wird
- **THEN** steht die Nummer des fünften Satzes auf dem Feld mit Rahmen in Textfarbe, Signal tragen nur die vier Haken (eine Gruppe) und „Pause starten“

### Requirement: Zahleneingabe mit Navigationsleiste

Beim Fokus auf ein Zahlenfeld SHALL über dem Ziffernblock eine Leiste mit „zurück“, „weiter“, „fertig“ und einem Button zum Ausblenden der Tastatur erscheinen, darüber die Timerleiste. „Weiter“ springt von Kg zu Wdh. und von Wdh. zum Kg-Feld des nächsten Satzes. Ein Tipp in ein Feld ohne Fokus sowie „weiter“ und „zurück“ MUST den Zielwert markieren, damit eine neue Zahl ihn ersetzt. Nach Sperren oder App-Wechsel MUST das Feld den Fokus nur behalten, wenn beim Verlassen die Tastatur offen war.

#### Scenario: Durch Sätze navigieren
- **GIVEN** das Wdh.-Feld von Satz 1 ist fokussiert und 6 ist eingetragen
- **WHEN** der Nutzer „weiter“ tippt
- **THEN** wird das Kg-Feld von Satz 2 fokussiert und der Wert 6 ist gespeichert

#### Scenario: Rückkehr mit offener Tastatur
- **GIVEN** das Kg-Feld von Satz 1 ist fokussiert und die Tastatur ist offen
- **WHEN** der Nutzer das iPhone sperrt und über die Live Activity zurückkehrt
- **THEN** hat das Kg-Feld weiter den Fokus und die Leiste mit dem Button zum Ausblenden der Tastatur ist sichtbar

#### Scenario: Rückkehr ohne offene Tastatur
- **GIVEN** ein Zahlenfeld hat den Fokus, die Tastatur ist aber nicht sichtbar
- **WHEN** die App zurückkehrt
- **THEN** hat kein Feld den Fokus und iOS blendet keine Tastatur ein

#### Scenario: Wert beim Antippen ersetzen
- **GIVEN** Satz 2 zeigt 80 kg
- **WHEN** der Nutzer das Kg-Feld antippt und 82,5 eingibt
- **THEN** steht 82,5 kg im Feld und nicht 8082,5

### Requirement: Übungsauswahl

Die Übungsauswahl SHALL als Sheet mit dem Standard-Kopf (Schließen links, Titel mittig, „+“ für eine neue Übung rechts) erscheinen, mit einem Suchfeld, direkt darunter dem Umschalter „Normal | Superset“ und einer Liste der Körperregionen mit Pfeilen; „Ohne Muskelzuordnung“ steht nur da, wenn es solche Übungen gibt. Im Superset-Modus sind mehrere Übungen markierbar; unten steht dann „Als Superset hinzufügen“, aktiv ab zwei Übungen.

#### Scenario: Supersatz wählen
- **GIVEN** die Übungsauswahl im Modus „Superset“
- **WHEN** der Nutzer in den Regionen „Arme“ und „Brust“ je eine Übung markiert und „Als Superset hinzufügen“ tippt
- **THEN** werden beide Übungen als Superset hinzugefügt

#### Scenario: Umschalter unter dem Suchfeld
- **GIVEN** die Übungsauswahl ist offen
- **WHEN** der Nutzer sie betrachtet
- **THEN** steht „Normal | Superset“ unter dem Suchfeld und über „Zuletzt verwendet“

#### Scenario: Superset mit nur einer Übung
- **GIVEN** die Übungsauswahl im Modus „Superset“
- **WHEN** der Nutzer erst eine Übung markiert hat
- **THEN** ist „Als Superset hinzufügen“ deaktiviert

### Requirement: Fehlwerte-Dialog und Zusammenfassung

Der Fehlwerte-Dialog SHALL wie in „Training beenden mit Fehlwerte-Dialog“ aufgebaut sein: Frage, ein Satz mit der Zahl der offenen Sätze, keine Liste. Die Zusammenfassung zeigt Illustration, motivierenden Titel, „Dein n. Training · m. diese Woche“, Volumen, Sätze und Wiederholungen als Kennung mit Anzeige, den besten Satz je Übung und „Noch nicht fertig? Training fortsetzen“. „Fertig“ MUST fest unten stehen und ohne Scrollen erreichbar sein, auch bei großer Schrift.

#### Scenario: Zusammenfassung
- **GIVEN** das 248. Training des Nutzers, das 4. in dieser Woche, wurde gerade beendet
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt sie „Dein 248. Training · 4. diese Woche“ und über „Noch nicht fertig? Training fortsetzen“ kann das Training wieder geöffnet werden, wobei die Endzeit entfernt wird

#### Scenario: Kennzahlen als Anzeigen
- **GIVEN** ein beendetes Training mit zwei Sätzen à 40 kg × 10
- **WHEN** die Zusammenfassung erscheint
- **THEN** steht „800“ mit „kg“ als Anzeige unter der Kennung „VOLUMEN“, und VoiceOver liest „Volumen, 800 Kilogramm“ als ein Element

#### Scenario: Ein Satz ohne Werte
- **GIVEN** ein aktives Training, in dem nur bei einem Satz die Wiederholungen fehlen
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt der Dialog „Training beenden?“, darunter steht nur „1 Satz ist noch offen.“

#### Scenario: Fertig fest unten
- **GIVEN** eine Zusammenfassung mit zwei Übungen auf 320 pt bei Textgröße 2
- **WHEN** sie erscheint und der Nutzer den Inhalt nach oben schiebt
- **THEN** ist „Fertig“ ohne Scrollen vollständig sichtbar, bleibt beim Scrollen fest unten stehen und schließt die Zusammenfassung

#### Scenario: Titel bei großer Schrift
- **GIVEN** Textgröße 2 auf 320 pt
- **WHEN** die Zusammenfassung erscheint
- **THEN** wächst „Stark gemacht!“ höchstens 1,5-fach und bricht nur zwischen den Wörtern um

### Requirement: Plan- und Wiederholen-Ansichten

Der Planeditor SHALL einen großen Titel, die tonale Taste „Training beginnen“, ein Panel mit Name und Notizen, die Wahl „Gewichte übernehmen“ („Aus letztem Training der Übung“ oder „Aus letztem Training mit diesem Plan“), je Eintrag ein Panel mit Satzanzahl und „Übung hinzufügen“ zeigen. „Training wiederholen“ ist ein Sheet mit „Training beginnen“ und den Vorwertquellen „Aktuellste“, „Wiederholtes Training“ und, nur bei Trainings aus einem Plan, „Trainingsplan“; die gewählte trägt einen Haken.

#### Scenario: Vorwertquelle beim Wiederholen
- **GIVEN** das Sheet „Training wiederholen“ für ein Training vom 9. Oktober
- **WHEN** der Nutzer „Wiederholtes Training“ wählt und „Training beginnen“ tippt
- **THEN** startet ein neues Training, dessen Platzhalter die Werte vom 9. Oktober zeigen

### Requirement: Satzlabel übernimmt Vorwerte

Das Statusfeld rechts in der Satzzeile SHALL eine Trefferfläche von 52 × 52 pt haben und nur dann tippbar sein, wenn der angezeigte Platzhalter (Vorwert oder Vorschlag) mindestens ein leeres Feld des Satzes füllen würde oder der Satz durch Tippen vollständig ist („Haken schließt getippten Satz ab“); sonst ist er für VoiceOver nur Anzeige. Die Übernahme SHALL genau die angezeigten Platzhalter speichern und mit leichter Haptik und der Ansage „Vorwert für Satz n übernommen“ bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver das Statusfeld erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

#### Scenario: Vorschlag übernehmen
- **GIVEN** Satz 1 zeigt den Vorschlag 92,5 × 6, die letzte Einheit war 90 kg × 12
- **WHEN** der Nutzer auf das Statusfeld tippt
- **THEN** speichert Satz 1 92,5 kg und 6 Wiederholungen

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe erfasst, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen, die Werte ohne Feldfläche auf der erledigten Tönung zeigen und das Statusfeld als gefülltes Signalquadrat mit Tintenhaken zeigen. Die Tönung ist nur in Mitternacht sichtbar. Ein erfasster Satz mit genau den Vorwerten ohne RIR und Notiz SHALL sich per Tipp auf den Haken wieder öffnen, nicht innerhalb von 500 ms nach dem Erfassen, damit ein Doppeltipp ihn nicht sofort zurücknimmt.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt und das Feld verlässt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an und zeigt den Haken von Satz 1 als gefülltes Signalquadrat

#### Scenario: Versehentlich übernommenen Satz wieder öffnen
- **GIVEN** Satz 2 wurde per Statusfeld mit den Vorwerten 80 kg × 8 erfasst
- **WHEN** der Nutzer eine Sekunde später den Haken erneut tippt
- **THEN** ist Satz 2 wieder offen und zeigt 80 kg × 8 als Vorwert

#### Scenario: Fehlerzeile auf der Tönung
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus, auch mit „Kontrast erhöhen“, und ein erfasster Satz
- **WHEN** der Nutzer in sein Gewichtsfeld „abc“ eingibt
- **THEN** steht „Kein gültiges Gewicht“ mit Fehlersymbol auf der Tönung der Zeile und erreicht mindestens 4,5:1

#### Scenario: Haken erst beim Verlassen
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und das Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt, aber im Feld bleibt
- **THEN** zeigt Satz 1 noch keinen Haken und keine Tönung, und es gibt noch keine Haptik

### Requirement: Trefferflächen der Übungskarte

Satznummer, Satzfelder und „Satz hinzufügen“ der Übungskarte SHALL mindestens 44 pt Trefferfläche haben, das Statusfeld 52 pt. Bei Textgröße 1,3 und 2 MUST die Satzzeile ohne Überlauf bleiben; Felder und Statusfeld wachsen bis Faktor 1,5 mit der Schrift.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2
- **WHEN** ein Training mit Satzzeilen angezeigt wird
- **THEN** läuft keine Satzzeile über, und die Satznummer hat mindestens 44 pt Trefferfläche

### Requirement: Fehler im Trainingsscreen

Fehler beim Laden oder Speichern eines Trainings SHALL fest über Timer- und Zahlenleiste stehen, nicht oben in der Liste, und angesagt werden. Ist eine Änderung ungespeichert, MUST „Erneut speichern“ angeboten werden; konnte das Training nicht geladen werden, MUST „Erneut laden“ angeboten werden.

#### Scenario: Speichern scheitert weiter unten
- **GIVEN** der Nutzer trägt in der dritten Übung einen Satz ein und das Speichern scheitert
- **WHEN** die Liste weiter unten steht
- **THEN** bleibt die Fehlermeldung mit „Erneut speichern“ über der Timerleiste sichtbar

### Requirement: Ladefehler der Zusammenfassung

Kann die Trainingszusammenfassung nicht geladen werden, SHALL sie „Erneut laden“ und „Fertig“ anbieten, weil das Vollbild keine Zurück-Geste hat. Das erfolgreiche Beenden eines Trainings SHALL mit Erfolgs-Haptik bestätigt werden.

#### Scenario: Zusammenfassung lädt nicht
- **GIVEN** das Lesen des Trainings scheitert
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt sie die Fehlermeldung mit „Erneut laden“ und „Fertig“, und „Fertig“ schließt sie

### Requirement: Kennzahlen der Zusammenfassung

Die Kennzahlen Volumen, Sätze und Wdh. SHALL je ein VoiceOver-Element aus Beschriftung und Wert sein und Zahlen mit Tausenderpunkt zeigen.

#### Scenario: Viele Wiederholungen
- **GIVEN** ein Training mit 1234 Wiederholungen
- **WHEN** die Zusammenfassung erscheint
- **THEN** steht „1.234“ unter „Wdh.“, und VoiceOver liest „Wdh. 1.234“

### Requirement: Tagebuchzeilen

Tagebuchzeilen SHALL beim Aufsetzen des Fingers eine Druckrückmeldung zeigen, für VoiceOver ein Button mit Titel, Datum, Dauer und Übungen sein und ihr Kontext-Sheet zusätzlich als Aktion „Aktionen“ anbieten. Übungszeilen SHALL die Satzzahl beschriften („3 Sätze · Bankdrücken“).

#### Scenario: Tagebuchzeile mit VoiceOver
- **GIVEN** ein Training „Push“ mit zwei Übungen
- **WHEN** VoiceOver die Zeile erreicht
- **THEN** liest es Titel, Datum, Dauer und beide Übungen als einen Button und bietet die Aktion „Aktionen“

### Requirement: Sheets im Training

Die Sheets der Übungsauswahl, des Umordnens, des Wiederholens und der Zeitwahl SHALL einen Griff zeigen und sich nach unten wischen lassen. Sheets mit Texteingaben MUST vor dem Verwerfen geänderter Eingaben durch Tippen auf den Hintergrund nachfragen.

#### Scenario: Notiz-Sheet mit Eingabe schließen
- **GIVEN** der Nutzer hat im Notiz-Sheet Text eingegeben
- **WHEN** er auf den Hintergrund tippt
- **THEN** fragt ein Dialog „Änderungen verwerfen?“, und „Weiter bearbeiten“ lässt das Sheet offen

### Requirement: Dehnen & Mobilität im Training

Ein Krafttraining SHALL am Ende einen Block „Dehnen & Mobilität“ mit höchstens 50 Einträgen aus dem Mobilitätskatalog besitzen können, auch mehrfach dieselbe Übung. Ein Eintrag MUST ID, vorhandene Katalog-ID, Position, Dauer von 5 bis 1.800 Sekunden und das aus dem Katalog kopierte „je Seite“ haben; bei „je Seite“ gilt die Dauer je Seite. Einträge sind keine Sätze; eigenständige Mobilitätseinheiten gehören nicht dazu.

#### Scenario: Eintrag hinzufügen
- **GIVEN** ein laufendes Training
- **WHEN** der Nutzer in der Karte „Dehnen & Mobilität“ „Übung hinzufügen“ wählt und im Auswahl-Sheet (Segment nach Art, Suche, Regionen-Filter) eine Dehnung mit 30 s Standarddauer und „je Seite“ wählt
- **THEN** steht der Eintrag mit Name, „30 s“ und „je Seite“ in der Karte

#### Scenario: Dauer ändern und Eintrag löschen
- **GIVEN** ein Eintrag mit 30 s
- **WHEN** der Nutzer die Dauer mit dem Stepper um 15 s erhöht und danach einen anderen Eintrag nach links wischt und löscht
- **THEN** zeigt der Eintrag 45 s, und der andere Eintrag ist entfernt
- **AND** der Stepper bleibt zwischen 5 s und 1.800 s

#### Scenario: Ungültige Dauer
- **WHEN** ein Training mit einem Mobilitätseintrag von 3 s oder mit einer unbekannten Katalog-ID gespeichert wird
- **THEN** lehnt der Server es mit einem Feldfehler ab und behält den vorherigen Stand

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Eintrag mit „je Seite“
- **WHEN** die Karte „Dehnen & Mobilität“ angezeigt wird
- **THEN** läuft keine Zeile über

### Requirement: Timer für Mobilitätseinträge

Ein Mobilitätseintrag SHALL über „Timer“ einen Countdown seiner Dauer mit der vorhandenen Timer-Komponente starten. Bei „je Seite“ MUST der Countdown zwei Phasen gleicher Dauer laufen, mit Haptik beim Seitenwechsel. Es entsteht keine neue Live Activity.

#### Scenario: Zwei Phasen je Seite
- **GIVEN** ein Eintrag mit 30 s je Seite
- **WHEN** der Nutzer „Timer“ startet
- **THEN** läuft zuerst ein Countdown von 30 s für die erste Seite, danach mit Haptik einer von 30 s für die zweite Seite

#### Scenario: Eine Phase ohne Seiten
- **GIVEN** ein Eintrag mit 60 s ohne „je Seite“
- **WHEN** der Nutzer „Timer“ startet
- **THEN** läuft genau ein Countdown von 60 s

### Requirement: Mobilitätseinträge synchronisieren

Die App SHALL die Mobilitätseinträge eines Trainings im Feld `mobilityEntries` senden und empfangen. Fehlt das Feld oder ist es `null`, MUST der Server die gespeicherten Einträge unverändert lassen (ältere Apps); eine leere Liste MUST alle Einträge löschen, eine Liste MUST sie ersetzen. Der Server MUST das Löschen vor dem Einfügen speichern, beides in einer Transaktion, damit gleiche IDs und Positionen beim Ersetzen keinen Konflikt auslösen. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Zwischen zwei Geräten
- **GIVEN** Gerät A speichert ein Training mit drei Mobilitätseinträgen
- **WHEN** Gerät B synchronisiert
- **THEN** zeigt Gerät B dieselben drei Einträge in derselben Reihenfolge und mit derselben Dauer

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Training mit zwei Mobilitätseinträgen auf dem Server
- **WHEN** eine ältere App den Titel ändert und `mobilityEntries` nicht sendet
- **THEN** bleiben beide Einträge erhalten, und der neue Stand enthält sie

#### Scenario: Leere Liste
- **GIVEN** ein Training mit zwei Mobilitätseinträgen
- **WHEN** die App das Training mit leerer Liste `mobilityEntries` speichert
- **THEN** hat das Training keine Mobilitätseinträge mehr

#### Scenario: Einträge umordnen
- **GIVEN** ein Training mit Einträgen A und B
- **WHEN** die App dieselben Einträge mit gleichen IDs in der Reihenfolge B, A speichert
- **THEN** speichert der Server die neue Reihenfolge ohne Konflikt

### Requirement: Dehnen & Mobilität in Detail und Verlauf

Trainingsdetail und Tagebuch SHALL einen vorhandenen Block „Dehnen & Mobilität“ mit Anzahl der Einträge und Gesamtdauer zeigen. Die Gesamtdauer MUST die Dauer bei „je Seite“ doppelt zählen und wird in ganzen Minuten gezeigt (kaufmännisch gerundet, mindestens 1 min). Das Detail SHALL zusätzlich jeden Eintrag mit Name und Dauer zeigen. Der Kalender zeigt nichts zusätzlich. Ohne Einträge entfällt der Block.

#### Scenario: Zusammenfassung im Tagebuch
- **GIVEN** ein abgeschlossenes Training mit sechs Mobilitätseinträgen von zusammen 420 s
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** zeigt die Zeile des Trainings „Dehnen & Mobilität · 6 Übungen · 7 min“

### Requirement: Haken speichert offenes Feld

Tippt der Nutzer das Statusfeld, während ein Feld desselben Satzes offen ist, MUST die App zuerst dessen Text speichern und die Tastatur schließen, bevor sie Vorwerte übernimmt.

#### Scenario: Statusfeld bei offenem Feld
- **GIVEN** Satz 1 zeigt den Vorwert 100 × 8 und sein leeres Kg-Feld ist fokussiert
- **WHEN** der Nutzer das Statusfeld tippt
- **THEN** ist Satz 1 mit 100 kg × 8 erfasst, kein Feld hat den Fokus und die Tastatur ist geschlossen

### Requirement: Wiederhergestellter Fokus markiert nichts

Stellt iOS den Fokus eines Zahlenfelds nach Sperren oder App-Wechsel wieder her, MUST der Wert unmarkiert bleiben; ohne offene Tastatur beim Verlassen MUST nach der Rückkehr kein Feld den Fokus haben.

#### Scenario: Wert bleibt nach der Rückkehr stehen
- **GIVEN** das Kg-Feld von Satz 1 zeigt 80 und ist bei offener Tastatur fokussiert
- **WHEN** der Nutzer das iPhone sperrt und zurückkehrt
- **THEN** hat das Kg-Feld wieder den Fokus, und 80 ist nicht markiert

### Requirement: Trainingsmenü mit Zustand

Das Menü „…“ eines Trainings SHALL ein Sheet „Optionen“ sein: unter „Aktionen“ zuerst („Als Trainingsplan speichern“, „Übungen neu anordnen“, „Titel ändern“), dann unter „Anzeige“ Einstellungen mit sichtbarem Zustand – Schalter „RIR anzeigen“ und „Details in Live-Aktivität“, „Aufwärmhinweis“ und „Gewichtseinheit“ mit ihrem Wert – und am Ende „Training löschen“ als rote Zeile mit Bestätigung. Schalter wirken sofort, das Sheet bleibt offen.

#### Scenario: RIR einschalten
- **GIVEN** ein aktives Training ohne RIR-Spalte
- **WHEN** der Nutzer im Menü „RIR anzeigen“ einschaltet
- **THEN** zeigt die Übungskarte die Spalte „RIR“ und das Menü bleibt offen

### Requirement: Neues Training aus dem Trainings-Tab

Oben rechts im Trainings-Tab SHALL auf allen Segmenten „+“ (VoiceOver „Training hinzufügen“) ein Pull-down-Menü mit „Leeres Training starten“ und „Cardio starten“ öffnen; ohne Cardio startet „+“ direkt ein leeres Training. Das Satzmenü öffnet als Pull-down an der Satznummer. Unter „Pläne“ stehen „Rhythmus“ als Zeile und „Neuer Plan“ als letzte Zeile der Liste.

#### Scenario: Cardio starten
- **GIVEN** der Trainings-Tab mit verfügbarem Cardio
- **WHEN** der Nutzer „+“ und dann „Cardio starten“ tippt
- **THEN** öffnet sich das Sheet „Cardio starten“ direkt aus dem Pull-down

### Requirement: Leiste des Trainings-Tabs

Der Trainings-Tab SHALL in allen Segmenten dieselbe Leiste zeigen: rechts „+“, links die tonale Kopftaste „Bearbeiten“ bzw. „Fertig“ nur dort und nur dann, wo der Inhalt bearbeitbar ist (Tagebuch mit Einträgen, Pläne mit Plänen), immer an derselben Stelle. Die Planliste MUST kein eigenes „Bearbeiten“ neben ihrer Überschrift zeigen.

#### Scenario: Gleiche Leiste in allen Segmenten
- **GIVEN** ein Tagebucheintrag und ein Plan
- **WHEN** der Nutzer zwischen Tagebuch, Pläne und Statistik wechselt
- **THEN** steht „+“ immer am selben Ort, die Kopftaste „Bearbeiten“ links in Tagebuch und Pläne an derselben Stelle und in Statistik nicht

#### Scenario: Leeres Tagebuch
- **GIVEN** das Tagebuch hat keine Einträge
- **WHEN** der Nutzer es öffnet
- **THEN** steht links kein „Bearbeiten“, und „+“ steht rechts

### Requirement: Position beim Wiederöffnen

Beim Wiederöffnen eines minimierten Trainings MUST der Trainingsscreen an der zuletzt gesehenen Position stehen. Klappt dabei eine Übung zu, die beim Verlassen offen stand, oder gibt es keine gemerkte Position, SHALL er bei einem Training mit erfassten Sätzen zur ersten unvollständigen Übung springen. Die Position gilt nur im Speicher und verfällt beim Beenden, Löschen oder Wechsel des Trainings.

#### Scenario: Position beim Wiederöffnen
- **GIVEN** der Nutzer hat bis zur dritten Übung gescrollt und das Training minimiert
- **WHEN** er es über die kompakte Leiste wieder öffnet
- **THEN** steht der Trainingsscreen wieder bei der dritten Übung

#### Scenario: Erledigte Übung klappt beim Wiederöffnen zu
- **GIVEN** der Nutzer hat den letzten Satz der Kniebeuge erfasst, Kniebeuge steht noch offen, und er minimiert das Training
- **WHEN** er es über die kompakte Leiste wieder öffnet
- **THEN** ist Kniebeuge zugeklappt und der Trainingsscreen steht bei der ersten unvollständigen Übung

### Requirement: Alternativen beim Ersetzen

Die Auswahl beim Ersetzen SHALL im Kopf „<Übung> ersetzen“ heißen, die Übung selbst nicht anbieten und oben „Alternativen“ zeigen: mit mindestens einem erfassten Satz trainierte Übungen mit denselben Hauptmuskeln, in der Rangfolge der Alternativen-Abfrage. Alle Zeilen zeigen beim Ersetzen „Hauptmuskel · Gerät“; bei Alternativen ist es ein gemeinsamer Hauptmuskel, ersatzweise ein anderer gemeinsamer Muskel. Ohne Muskelzuordnung, ohne passende Historie und beim Suchen entfällt der Abschnitt.

#### Scenario: Alternativen beim Ersetzen
- **GIVEN** Langhantel-Bankdrücken (Brust) im Training und Kurzhantel-Bankdrücken (Brust, Kurzhantel) mit erfassten Sätzen in der Historie
- **WHEN** der Nutzer im Blockmenü „Ersetzen“ wählt
- **THEN** heißt das Sheet „Langhantel-Bankdrücken ersetzen“, und unter „Alternativen“ steht Kurzhantel-Bankdrücken mit „Brust · Kurzhantel“
- **AND** Langhantel-Bankdrücken fehlt in der Auswahl

#### Scenario: Suchen beim Ersetzen
- **GIVEN** die Auswahl beim Ersetzen zeigt „Alternativen“
- **WHEN** der Nutzer etwas ins Suchfeld eingibt
- **THEN** entfällt der Abschnitt „Alternativen“, und jede Trefferzeile zeigt „Hauptmuskel · Gerät“

### Requirement: Erledigte Übungen zusammenklappen

Im laufenden Training SHALL eine Übung, deren Sätze alle erfasst sind, zu einer Zeile mit Haken, Name, „n/n Sätze“ und den erfassten Werten in Kurzform zusammenklappen; ein Tipp klappt sie auf. Sie MUST NOT im Moment ihres letzten Hakens zuklappen, sondern erst, wenn danach in einer anderen Übung etwas geändert oder das Training wieder geöffnet wird; die bearbeitete Übung bleibt dabei an ihrer Stelle im Bild. Leere und beendete Trainings klappen nichts zu.

#### Scenario: Letzter Satz klappt nicht sofort zu
- **GIVEN** Kniebeuge mit zwei von drei erfassten Sätzen
- **WHEN** der Nutzer Satz 3 erfasst
- **THEN** bleibt Kniebeuge offen

#### Scenario: Zuklappen nach Änderung in einer anderen Übung
- **GIVEN** Kniebeuge ist mit 95 kg × 8, 7 und 8 vollständig erfasst und steht noch offen
- **WHEN** der Nutzer danach in Bankdrücken einen Wert einträgt
- **THEN** zeigt Kniebeuge die Zeile „Kniebeuge · 3/3 Sätze · 95 kg × 8, 7, 8“
- **AND** Bankdrücken bleibt an derselben Bildschirmstelle

#### Scenario: Zahlenleiste überspringt zugeklappte Übungen
- **GIVEN** Kniebeuge ist zugeklappt und steht zwischen Bankdrücken und Rudern
- **WHEN** der Nutzer im Wdh.-Feld des letzten Bankdrück-Satzes „weiter“ tippt
- **THEN** wird das Kg-Feld des ersten Rudern-Satzes fokussiert, und Kniebeuge bleibt zugeklappt

#### Scenario: Zugeklappte Übung aufklappen
- **GIVEN** Kniebeuge ist zugeklappt
- **WHEN** der Nutzer die Zeile antippt
- **THEN** zeigt Kniebeuge wieder alle Sätze

### Requirement: Aktive Übung als Jetzt-Karte

Die Übung mit dem aktuellen Satz (erster offener Satz des laufenden Trainings; ein Satz mit laufender Eingabe gilt bis zu deren Abschluss als offen) SHALL die Jetzt-Karte sein: Kante in Textfarbe, darüber der Kicker „SATZ 3 VON 4“, der Name groß als Überschrift und, solange keine Pause läuft, der Glow. Läuft eine Pause, trägt die Pausenleiste den Glow.

#### Scenario: Aktive Übung als Jetzt-Karte
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und Bankdrücken mit drei Sätzen, Satz 1 erledigt
- **WHEN** keine Pause läuft
- **THEN** steht über „Bankdrücken“ der Kicker „SATZ 2 VON 3“ in Mint, die Karte trägt den einzigen Glow des Screens, und VoiceOver liest „Satz 2 von 3“ und „Bankdrücken“ als Überschrift

#### Scenario: Glow wandert ins Pausenfenster
- **GIVEN** die aktive Übung trägt den Glow
- **WHEN** eine Pause startet
- **THEN** trägt die Pausenleiste den Glow und die Übungskarte keinen mehr; nach dem Ende der Pause kehrt er auf die Karte zurück

#### Scenario: Letzter Satz während der Eingabe
- **GIVEN** Bankdrücken mit zwei Sätzen, Satz 1 erledigt, Satz 2 hat 80 kg und sein Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt
- **THEN** bleibt Bankdrücken die Jetzt-Karte mit „SATZ 2 VON 2“, bis das Feld verlassen wird

### Requirement: Satzmenü an der Satznummer

Ein Tipp auf die Satznummer SHALL das Satzmenü mit Satzart, „Notiz zum Satz“, Duplizieren, Verschieben und Entfernen öffnen. Die Taste MUST mindestens 44 × 44 pt Trefferfläche haben; Ziffer und Menüpfeil wachsen mit der Textgröße bis zum 1,5-fachen. VoiceOver nennt sie „Satzmenü“ mit dem Hinweis „Satz 1: Art, Notiz, Duplizieren, Entfernen“. Ein Satz mit Notiz trägt oben rechts an der Taste ein kleines Notiz-Symbol, der Hinweis endet dann mit „mit Notiz“.

#### Scenario: Satzmenü erkennbar mit Notiz zum Satz
- **GIVEN** Satz 1 von Bankdrücken ohne Notiz
- **WHEN** der Nutzer die Nummer mit dem Menüpfeil tippt und „Notiz zum Satz“ wählt
- **THEN** öffnet sich der Editor „Notiz zum Satz“, und die gespeicherte Notiz steht unter der Zeile von Satz 1

#### Scenario: Menüpfeil wächst mit der Schrift
- **GIVEN** ein laufendes Training bei Textgröße 2,0
- **WHEN** die Satzzeilen erscheinen
- **THEN** ist der Menüpfeil 1,5-mal so groß wie bei Textgröße 1, die Trefferfläche der Satznummer mindestens 44 × 44 pt, und nichts läuft über

#### Scenario: Satz mit Notiz
- **GIVEN** Satz 2 von Bankdrücken hat die Notiz „Griff eng“
- **WHEN** das Training angezeigt wird
- **THEN** trägt die Nummer von Satz 2 das Notiz-Symbol, Satz 1 nicht, und VoiceOver hört bei Satz 2 „mit Notiz“

### Requirement: Notiz zum aktuellen Satz

Unter dem aktuellen Satz SHALL neben „zuletzt 95 × 8“ die leise Zeilenaktion „Notiz zum Satz“ (Sprechblase, 500) stehen, ohne Vorwert allein; passt sie nicht daneben, steht sie darunter. Sie öffnet den Editor der Satznotiz. Hat der Satz schon eine Notiz, MUST die Aktion fehlen: Die Notiz steht unter der Zeile und öffnet sich per Tipp. Andere Sätze erreichen ihre Notiz über das Satzmenü.

#### Scenario: Satznotiz ohne Umweg
- **GIVEN** ein laufendes Training, Satz 1 von Bankdrücken ist der aktuelle und hat keine Notiz
- **WHEN** der Nutzer unter der Zeile „Notiz zum Satz“ tippt, „Letzte Wdh. mit Hilfe“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz an Satz 1 gespeichert und steht unter seiner Zeile, und die Aktion „Notiz zum Satz“ entfällt

#### Scenario: Nur am aktuellen Satz
- **GIVEN** Bankdrücken mit zwei offenen Sätzen
- **WHEN** das Training angezeigt wird
- **THEN** trägt nur Satz 1 die Aktion „Notiz zum Satz“, rechts neben „zuletzt 95 × 8“

#### Scenario: Notiz zum Satz bei großer Schrift
- **GIVEN** ein laufendes Training auf 320 pt bei Textgröße 1,3 oder 2,0
- **WHEN** der aktuelle Satz erscheint
- **THEN** ist „Notiz zum Satz“ vollständig im Bild, und nichts läuft über

### Requirement: Erster Satz früh im Bild bei großer Schrift

Ab Textgröße 1,3 SHALL das laufende Training den ersten Satz nach oben rücken: Der Aufwärmhinweis steht einzeilig, wächst höchstens 1,5-fach und wird gekürzt, zuerst um die wiederholte Einheit („Aufwärmen 47,5 · 75 kg“), dann um das Wort („47,5 · 75 kg“), erst danach mit Auslassungszeichen; VoiceOver hört den ganzen Hinweis. Titel und Übungsname wachsen höchstens 1,5-fach, die Abstände über den Übungen werden knapper. Die Hinweiszeile zum Vorschlag bricht um und darf ihn verschieben.

#### Scenario: Aufwärmhinweis bei großer Schrift
- **GIVEN** Kniebeuge mit Vorwert 95 kg und den Standardstufen, Textgröße 2,0 auf 320 pt
- **WHEN** das Training angezeigt wird
- **THEN** steht neben der Flamme einzeilig „47,5 · 75 kg“, und VoiceOver liest „Aufwärmhinweis: Aufwärmen 47,5 kg · 75 kg“

#### Scenario: Aktueller Satz im ersten Bild
- **GIVEN** ein laufendes Training mit Kniebeuge und drei offenen Sätzen ohne Hinweiszeile zum Vorschlag auf 320 × 568 pt bei Textgröße 2,0
- **WHEN** das Training erscheint
- **THEN** stehen die Felder des aktuellen Satzes und „Notiz zum Satz“ ohne Scrollen im Bild, und nichts läuft über

#### Scenario: Normale Schrift unverändert
- **GIVEN** dieselbe Übung bei Textgröße 1
- **WHEN** das Training angezeigt wird
- **THEN** steht der Hinweis vollständig als „Aufwärmen 47,5 kg · 75 kg“

#### Scenario: Hinweiszeile bei großer Schrift
- **GIVEN** Kniebeuge mit einem Vorschlag und der Hinweiszeile auf 320 × 568 pt bei Textgröße 2,0
- **WHEN** das Training angezeigt wird
- **THEN** steht die Hinweiszeile mehrzeilig und vollständig über dem Aufwärmhinweis, und nichts läuft über

### Requirement: Erfasster Satz wählt die Pausenart vor

Wird im aktiven Training ein Satz erstmals erfasst, SHALL die nächste Pause die Art Aufwärmen bei einem Aufwärmsatz und sonst Normal erhalten; ein Dropsatz gilt als Normal. Das MUST ohne Automatik keine Pause starten und eine laufende oder angehaltene Pause unverändert lassen. Korrekturen fertiger Sätze und das Öffnen historischer Trainings wählen nichts vor; „Als Aufwärmsätze eintragen“ wählt höchstens einmal Aufwärmen vor, wenn dabei vollständige Sätze entstanden sind.

#### Scenario: Aufwärmsatz erfasst
- **GIVEN** die Vorgaben 2:00 und 3:00, „Timer automatisch starten“ ist aus und keine Pause läuft
- **WHEN** der Nutzer einen Aufwärmsatz vollständig einträgt
- **THEN** startet keine Pause, und die Timeransicht zeigt 2:00 im Bereit-Zustand

#### Scenario: Arbeitssatz nach Aufwärmen
- **GIVEN** die nächste Pausenart ist Aufwärmen
- **WHEN** der Nutzer einen Arbeitssatz vollständig einträgt
- **THEN** steht 3:00 bereit

#### Scenario: Fertigen Satz korrigieren
- **GIVEN** ein vollständiger Aufwärmsatz und die nächste Pausenart Normal
- **WHEN** der Nutzer dessen Gewicht ändert
- **THEN** bleibt die nächste Pausenart Normal

#### Scenario: Vorwahl erst nach Abschluss der Eingabe
- **GIVEN** die nächste Pausenart ist Normal und ein Aufwärmsatz hat 40 kg
- **WHEN** der Nutzer „5“ ins Wdh.-Feld tippt und im Feld bleibt
- **THEN** bleibt die nächste Pausenart Normal, bis er das Feld verlässt; danach steht Aufwärmen bereit

### Requirement: Vorschläge gekennzeichnet

Unter jedem Gewichts- oder Wiederholungsfeld, dessen angezeigter Text leer ist und das einen Vorwert zeigt, SHALL die nicht interaktive Beschriftung „Vorschlag“ in Caption und Sekundärtext stehen. VoiceOver MUST dieses Feld als „Vorwert <Wert>, Vorschlag, noch nicht eingetragen“ ansagen, ohne die Beschriftung zusätzlich vorzulesen. Ab dem ersten eigenen Zeichen entfallen Beschriftung und Ansage für dieses Feld; der Platz der Beschriftung bleibt reserviert, solange die Zeile offen ist.

#### Scenario: Gemischte Zeile
- **GIVEN** Satz 1 zeigt die Vorschläge 100 × 8
- **WHEN** der Nutzer ins Gewichtsfeld „1“ tippt
- **THEN** steht „Vorschlag“ nur noch unter dem Wiederholungsfeld, VoiceOver nennt für das Gewicht keinen Vorwert mehr, und die Zeile behält ihre Höhe

#### Scenario: Fokus im vorherigen Satz
- **GIVEN** Satz 1 ist erfasst, Satz 2 zeigt die Vorschläge 100 × 7 und das Wiederholungsfeld von Satz 1 hat den Fokus
- **WHEN** die Übungskarte angezeigt wird
- **THEN** stehen 100 und 7 normal in Platzhalterfarbe mit je „Vorschlag“ darunter, und Satz 2 hat keine gespeicherten Werte

#### Scenario: Löschen zeigt den Vorschlag wieder
- **GIVEN** der Nutzer hat ins leere Wiederholungsfeld mit Vorwert 8 die Zahl 9 getippt
- **WHEN** er die 9 wieder löscht
- **THEN** erscheinen 8 als Vorschlag und „Vorschlag“ darunter, und die gespeicherten Wiederholungen bleiben leer

#### Scenario: Erfasster Satz ohne Kennzeichnung
- **GIVEN** ein Satz ist mit 100 kg × 8 erfasst
- **WHEN** die Übungskarte angezeigt wird
- **THEN** steht unter seinen Feldern kein „Vorschlag“ und keine reservierte Leerzeile

### Requirement: Puls im Trainingsscreen

Ein aktives Training SHALL im Kopf neben der Laufzeit den aktuellen Puls zeigen, solange die gewählte Pulsquelle (Apple Watch oder Gurt) als verbunden gilt, ein Gurt nur mit höchstens 10 s altem Wert, auch bei ausgeschalteter Aufzeichnung. Ohne Quelle MUST die Anzeige fehlen. Ist „Puls im Krafttraining aufzeichnen“ an, MUST die App den Puls über das ganze Training als 5-s-Reihe mit dem Namen der Quelle aufzeichnen und beim Beenden am Training speichern; ein verworfenes Training speichert nichts.

#### Scenario: Gurt verbunden
- **GIVEN** ein aktives Training und ein verbundener Gurt mit 128 bpm
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf neben der Laufzeit „128 bpm“

#### Scenario: Keine Quelle
- **GIVEN** ein aktives Training ohne gemerkte Pulsquelle
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf keinen Puls

#### Scenario: Uhr-Wert verzögert
- **GIVEN** ein aktives Training mit verbundener Apple Watch, deren letzter Wert 30 s alt am iPhone ankam
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf weiter diesen Puls, bis die Quelle nicht mehr als verbunden gilt

#### Scenario: Gurt ohne Messwert
- **GIVEN** ein aktives Training, der Gurt bleibt verbunden, sein letzter Wert ist 11 s alt
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf keinen Puls

#### Scenario: Aufzeichnung über Pausen und Hintergrund
- **GIVEN** die Aufzeichnung ist an, der Gurt „Polar H10“ ist verbunden und ein Training läuft 40 min
- **WHEN** der Nutzer zwischendurch 10 min eine andere App nutzt und danach das Training beendet
- **THEN** speichert das Training eine Reihe in 5-s-Werten vom Start bis zum Ende, auch für die 10 min im Hintergrund, und „Polar H10“ als Quelle

#### Scenario: Training verwerfen
- **GIVEN** die Aufzeichnung läuft in einem aktiven Training
- **WHEN** der Nutzer das Training verwirft
- **THEN** speichert die App keine Pulsreihe und beendet die Aufzeichnung

#### Scenario: Abmelden während eines Trainings
- **GIVEN** die App zeichnet in einem aktiven Training den Puls mit eigener Überwachung auf
- **WHEN** der Nutzer sich abmeldet oder das Konto wechselt
- **THEN** sichert die App den Entwurf des Kontos und beendet die Überwachung; meldet sich dasselbe Konto wieder an, zeichnet sie weiter auf, und die Werte dazwischen fehlen

#### Scenario: Gleichzeitige Cardio-Einheit
- **GIVEN** eine Cardio-Einheit misst mit dem Gurt den Puls, und der Nutzer startet ein Krafttraining
- **WHEN** beide laufen
- **THEN** zeichnet das Krafttraining dieselben Werte auf, ohne die Messung der Cardio-Einheit zu stören

### Requirement: Apple Watch im Krafttraining

Ist die Uhr als Pulsquelle gemerkt, MUST die Gainer-Watch-App beim Start eines Krafttrainings automatisch starten. Ihre Hauptseite SHALL je Zustand die Hauptinfo groß zeigen: Satz bereit (Übung, Satzpunkte, „Satz n/m“ bzw. „Aufwärmen“, „zuletzt …“ und Wertfelder, sonst das Ziel), Pause (Restzeit, nächster Satz oder nächste Übung), „Alle Sätze erledigt“ oder „Noch keine Übung“. „Training beenden“ MUST auf der Steuerseite stehen. Ihre Sitzung misst zusätzlich aktive Energie für das iPhone.

#### Scenario: Training mit Uhr
- **GIVEN** die Uhr ist als Pulsquelle gemerkt
- **WHEN** der Nutzer auf dem iPhone ein Training startet und Bankdrücken mit drei Sätzen und Vorwert 80 kg × 8 einträgt
- **THEN** zeigt die Hauptseite der Uhr „Bankdrücken“, drei Satzpunkte mit dem ersten umrandet, „Satz 1/3“, „zuletzt 80 × 8“, die Felder „Kg“ mit 80 und „Wdh.“ mit 8 und „Satz erledigt“, nach „Pause starten“ groß den Countdown mit „Nächster Satz 80 kg × 8“, und das iPhone erhält ihre Energie

#### Scenario: Satzpunkte nach Abhaken am iPhone
- **GIVEN** ein aktives Training mit Bankdrücken, vier Sätzen, davon zwei erfasst
- **WHEN** der Nutzer am iPhone Satz 3 abhakt
- **THEN** zeigt die Uhr drei gefüllte Punkte, den vierten umrandet und „Satz 4/4“, und VoiceOver liest „Satz 4 von 4, 3 erledigt“

#### Scenario: Aufwärmsatz
- **GIVEN** der nächste offene Satz ist ein Aufwärmsatz
- **WHEN** die Uhr ihn zeigt
- **THEN** steht unter den Satzpunkten „Aufwärmen“ statt „Satz n/m“

#### Scenario: Nächste Übung in der Pause
- **GIVEN** der zuletzt erledigte Satz gehört zu Bankdrücken, der nächste offene Satz zu Kniebeuge mit Vorwert 100 kg × 5, und der Pausentimer läuft
- **WHEN** die Uhr die Pause zeigt
- **THEN** steht unter der Restzeit „Nächste Übung“ mit „Kniebeuge“ und „100 kg × 5“ statt „Nächster Satz“, ohne Wertfelder

#### Scenario: Alle Sätze erledigt
- **GIVEN** ein aktives Training, alle Sätze erfasst, kein Pausentimer läuft
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht groß „Alle Sätze erledigt“ mit der Dauer, und die Hauptaktion ist „Training beenden“

#### Scenario: Noch keine Übung
- **GIVEN** ein aktives Training ohne einen einzigen Satz
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht „Noch keine Übung“ mit dem Hinweis „Übung am iPhone hinzufügen“ und ohne Hauptaktion

### Requirement: Satz von der Uhr abhaken

„Satz erledigt“ auf der Uhr MUST den nächsten offenen Satz auf dem iPhone mit den auf der Uhr gezeigten Werten abhaken wie ein Tipp auf seinen Satzstatus und dabei wie auf dem iPhone die Satzzeit setzen. Die Uhr MUST den Knopf nur anbieten, wenn die Werte den Satz vollständig machen. Befehle für ein anderes Training, für einen Satz, der weder der nächste offene noch schon erfasst ist, oder mit ungültigen Werten MUST das iPhone verwerfen. RIR und Notiz des Satzes bleiben unverändert.

#### Scenario: Satz von der Uhr abhaken
- **GIVEN** ein aktives Training, nächster offener Satz „Bankdrücken Satz 2 von 4“ mit Vorwert 80 kg × 8
- **WHEN** der Nutzer auf der Uhr ohne Drehen „Satz erledigt“ tippt
- **THEN** steht auf dem iPhone 80 kg × 8 in Satz 2, der Satz gilt als erfasst, und die Uhr zeigt Satz 3

#### Scenario: Eine Wiederholung weniger
- **GIVEN** der nächste offene Satz hat Vorwert 80 kg × 8
- **WHEN** der Nutzer „Wdh.“ auf der Uhr auf 7 dreht und „Satz erledigt“ tippt
- **THEN** zeigt das iPhone in diesem Satz 80 × 7, und der Satz gilt als erfasst

#### Scenario: Kein Vorwert
- **GIVEN** der nächste offene Satz gehört zu einer Übung, die nie eingetragen wurde
- **WHEN** die Uhr den Satz zeigt und der Nutzer 40 kg und 10 Wdh. einstellt und „Satz erledigt“ tippt
- **THEN** standen zuvor beide Felder auf „–“ mit „Mit Krone einstellen“ und gedämpftem „Satz erledigt“, und das iPhone zeigt genau 40 × 10

#### Scenario: Startwerte aus dem letzten Satz
- **GIVEN** der nächste offene Satz hat keinen Vorwert, ein vorheriger Satz derselben Übung im Training ist mit 60 kg × 8 erfasst
- **WHEN** die Uhr den Satz zeigt und der Nutzer ohne Drehen „Satz erledigt“ tippt
- **THEN** standen die Felder auf 60 und 8, und das iPhone trägt 60 × 8 ein

#### Scenario: Satzzeit von der Uhr
- **GIVEN** ein aktives Training, nächster offener Satz mit Vorwert, die Puls-Aufzeichnung ist aus
- **WHEN** der Nutzer um 18:05:30 auf der Uhr „Satz erledigt“ tippt
- **THEN** trägt der Satz 18:05:30 als Satzzeit

#### Scenario: Uhr bei aktivem Vorschlag
- **GIVEN** das iPhone zeigt für Bankdrücken den Vorschlag 80 kg × 9, die letzte Einheit war 80 kg × 8, und die Uhr zeigt „80 kg × 8“
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** speichert Satz 1 80 kg × 8

#### Scenario: Ungültige Werte
- **GIVEN** ein aktives Training mit offenem Satz
- **WHEN** ein Befehl „Satz erledigt“ mit 0 Wdh., mehr als 10000 Wdh., einem Gewicht über 10000 kg oder einem nicht endlichen Gewicht ankommt
- **THEN** verwirft das iPhone den Befehl und ändert nichts

#### Scenario: RIR und Notiz bleiben
- **GIVEN** der nächste offene Satz hat am iPhone RIR 2 und eine Notiz
- **WHEN** der Nutzer ihn auf der Uhr mit 80 × 7 abhakt
- **THEN** trägt der Satz 80 × 7 mit unverändertem RIR und unveränderter Notiz

#### Scenario: Fremdes Training oder anderer Satz
- **GIVEN** ein aktives Training mit offenem Satz 2 und unerfasstem Satz 3
- **WHEN** ein Befehl „Satz erledigt“ mit fremder Session-ID oder für Satz 3 ankommt
- **THEN** verwirft das iPhone den Befehl und ändert nichts

### Requirement: Training von der Uhr beenden

„Training beenden“ auf der Steuerseite der Uhr, bei allen erledigten Sätzen auch als Hauptaktion, MUST das Training wie „Beenden“ in der App beenden: mit Fehlwerten zeigt das iPhone den Fehlwerte-Dialog, sonst endet es direkt. Ist der Trainingsscreen offen, MUST das iPhone ihn erst nach vorn holen und dann im Screen fragen bzw. beenden. Schließt sich der Dialog ohne Wahl, MUST er beim nächsten Öffnen des Screens wieder erscheinen; „Weitertrainieren“ verwirft das Beenden.

#### Scenario: Beenden mit Fehlwerten
- **GIVEN** ein aktives Training mit zwei Sätzen ohne Werte
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Training beenden“ tippt
- **THEN** öffnet das iPhone das Training und zeigt den Dialog „Training beenden?“

#### Scenario: Beenden ohne Fehlwerte
- **GIVEN** ein aktives Training, alle Sätze erfasst, Trainingsscreen geschlossen
- **WHEN** der Nutzer auf der Hauptseite der Uhr „Training beenden“ tippt
- **THEN** ist das Training beendet und erscheint im Tagebuch

#### Scenario: Beenden mit offenem Trainingsscreen
- **GIVEN** ein aktives Training mit einem Satz ohne Werte, Trainingsscreen offen
- **WHEN** der Nutzer auf der Uhr „Training beenden“ tippt
- **THEN** bleibt der Dialog „Training beenden?“ im Screen stehen, und „Ohne Werte beenden“ beendet das Training

#### Scenario: Rückkehr aus dem Hintergrund
- **GIVEN** die App ist im Hintergrund, der Trainingsscreen offen und ein Satz ohne Werte
- **WHEN** der Nutzer auf der Uhr „Training beenden“ tippt und die App danach über die Live Activity öffnet
- **THEN** zeigt der Trainingsscreen den Dialog „Training beenden?“

### Requirement: Gleichzeitige Befehle von Uhr und Karte
Während „Satz erledigt“ für einen Satz läuft, MUST NOT „−“ und „+“ der Live-Aktivität dessen Werte ändern. Während das iPhone ein Training beendet, MUST ein Befehl von Uhr oder Live-Aktivität warten; danach ändert er nichts, und das Training bleibt beendet. Ein vorher gespeicherter Satz MUST erhalten bleiben.

#### Scenario: Anpassen während „Satz erledigt“
- **GIVEN** „Satz erledigt“ läuft für den gezeigten Satz
- **WHEN** der Nutzer „−“ oder „+“ dieses Satzes antippt
- **THEN** bleiben dessen Werte unverändert
- **AND** nach dem Ende des Befehls wirken „−“ und „+“ wieder

#### Scenario: Befehl während des Beendens
- **GIVEN** das iPhone beendet gerade ein Training mit einem gespeicherten Satz
- **WHEN** „Satz erledigt“ der Uhr für einen weiteren Satz eintrifft
- **THEN** wartet der Befehl und ändert danach nichts
- **AND** das Training bleibt beendet und der gespeicherte Satz erhalten

### Requirement: Cardio-Blöcke im Training

Ein Training mit Cardio-Blöcken SHALL die Blöcke mit Lage „vorher“ in der Karte „Cardio vorher“ über den Übungen und die mit Lage „danach“ in der Karte „Cardio danach“ unter den Übungen zeigen, jeweils mit Sportart, Zieldauer, Art und Intensitätshinweis. Jede Zeile SHALL einen Haken haben, mit dem der Nutzer den Block von Hand als erledigt markiert oder die Markierung zurücknimmt. Ohne Blöcke entfallen die Karten. Ein Training MUST höchstens 10 Blöcke mit denselben Grenzen wie im Plan haben.

#### Scenario: Block abhaken
- **GIVEN** ein laufendes Training aus „Push“ mit „Crosstrainer · 5 min“ vorher
- **WHEN** der Nutzer den Haken der Zeile tippt
- **THEN** ist der Block erledigt, das Training gespeichert, und ein zweiter Tipp nimmt das zurück

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Block mit Intensitätshinweis
- **WHEN** die Karte „Cardio vorher“ angezeigt wird
- **THEN** läuft keine Zeile über

### Requirement: Cardio-Block automatisch erledigt

Eine aus einem Cardio-Block gestartete Einheit MUST genau diesen Block erledigen, auch mit anderer Sportart; aus dem Plan gestartet am selben lokalen Tag dessen Kopie im Training. Jede andere Einheit derselben Sportart am lokalen Tag des Trainings MUST einen Block erledigen: in Start- und Listenreihenfolge den ersten freien ohne Haken von Hand, sonst den ersten mit Haken. Gespeichert wird das nicht; ohne Einheit gilt der Haken. App und Server MUST gleich entscheiden (Fixture).

#### Scenario: Einheit aus Apple Health
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“, und Apple Health liefert heute ein Crosstrainer-Workout
- **WHEN** der Nutzer den Trainingsscreen öffnet
- **THEN** ist der Block erledigt, die Zeile nennt „Cardio-Einheit erfasst“, und ihr Haken lässt sich nicht öffnen

#### Scenario: Andere Sportart oder anderer Tag
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“
- **WHEN** heute nur eine Einheit auf dem Rad-Ergometer und gestern eine auf dem Crosstrainer existiert
- **THEN** ist der Block offen

#### Scenario: Nachgetragene Einheit
- **GIVEN** ein Training von gestern mit „Laufen · 10 min“
- **WHEN** der Assistent für gestern einen Lauf mit `log_cardio_session` nachträgt
- **THEN** zeigt `get_workout` den Block als erledigt durch eine Cardio-Einheit, wie in der App

#### Scenario: Zwei gleiche Blöcke
- **GIVEN** ein Training mit „Crosstrainer · 5 min“ vorher und „Crosstrainer · 10 min“ danach
- **WHEN** der Nutzer den Block „danach“ startet und die Einheit beendet
- **THEN** ist nur der Block „danach“ erledigt

#### Scenario: Eine Einheit aus Apple Health bei zwei gleichen Blöcken
- **GIVEN** dasselbe Training, der Block „vorher“ ist von Hand abgehakt
- **WHEN** Apple Health eine Crosstrainer-Einheit vom selben Tag liefert
- **THEN** erledigt sie den Block „danach“, und „vorher“ bleibt von Hand erledigt

#### Scenario: Erst Cardio aus dem Plan, dann das Training
- **GIVEN** der Nutzer hat heute den Block „vorher“ direkt aus dem Plan „Push“ gestartet und beendet
- **WHEN** er danach „Push“ startet
- **THEN** ist der Block „vorher“ im Training erledigt

### Requirement: Getippter Satz gilt mit Abschluss der Eingabe als erfasst

Wird ein Satz durch Tippen in Kg, Wdh. oder RIR vollständig, MUST er erst als erfasst gelten, wenn die Eingabe abgeschlossen ist: Das Feld verliert den Fokus (weiter, zurück, fertig, Tastatur ausblenden, Statusfeld, Schließen des Trainingsscreens) oder die App geht in den Hintergrund. Erst dann SHALL die App Haptik, Ansage, Haken, Tönung, Pausenvorwahl, Autostart und Signaltaste einmal mit dem endgültigen Wert auslösen. Statusfeld, Uhr und Vorwerte erfassen sofort.

#### Scenario: Mehrstellige Wiederholungen
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und das Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „1“ und „2“ tippt und dann „weiter“ tippt
- **THEN** bleibt die Tastatur bis „weiter“ offen, 12 ist gespeichert, und erst nach „weiter“ kommen genau einmal Haptik und „Bankdrücken: Satz 1 erfasst“, gleichzeitig mit Haken und Tönung

#### Scenario: Ziffer vor dem Verlassen gelöscht
- **GIVEN** Satz 1 hat 80 kg und der Nutzer hat „1“ ins Wdh.-Feld getippt
- **WHEN** er die Ziffer löscht und das Feld mit „fertig“ verlässt
- **THEN** gibt es keine Haptik, keine Ansage und keine Pausenvorwahl, und Satz 1 bleibt offen

#### Scenario: App geht während der Eingabe in den Hintergrund
- **GIVEN** „Timer automatisch starten“ ist an, Satz 1 hat 80 kg und im fokussierten Wdh.-Feld steht 12
- **WHEN** die App in den Hintergrund geht
- **THEN** gilt Satz 1 als erfasst und die Pause läuft; kehrt der Nutzer mit offener Tastatur zurück, hat das Wdh.-Feld weiter den Fokus

#### Scenario: Prozessabbruch vor dem Verlassen
- **GIVEN** Satz 1 hat 80 kg und im fokussierten Wdh.-Feld steht 12
- **WHEN** das Betriebssystem die App beendet, bevor das Feld verlassen wird
- **THEN** sind nach dem Neustart 80 kg × 12 gespeichert, Satz 1 gilt als erfasst, und es gibt keine nachträgliche Haptik oder Ansage

#### Scenario: Aktueller Satz bleibt bis zum Verlassen
- **GIVEN** Bankdrücken Satz 2 von 3 ist der aktuelle Satz mit 80 kg und sein Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt
- **THEN** zeigen Kicker, Jetzt-Karte, Live Activity und Uhr weiter Satz 2, und nach dem Verlassen des Feldes zeigen alle gemeinsam Satz 3

#### Scenario: Statusfeld erfasst sofort
- **GIVEN** Satz 2 zeigt die Vorschläge 80 × 8 und kein Feld ist fokussiert
- **WHEN** der Nutzer auf den Satzstatus tippt
- **THEN** gilt Satz 2 sofort als erfasst, mit Haptik und Ansage

### Requirement: Hinweis bei auffälligem Satz

Weicht ein erfasster Satz des laufenden Trainings nach der Regel „Auffällige Sätze“ (`year-review`) vom Median der Arbeitssätze derselben Übung und Art aus beendeten Trainings ab, SHALL die App auf dem iPhone unter dem Satz den üblichen Wert mit „Korrigieren“ und „Stimmt so“ zeigen. Der Satz bleibt gespeichert; der Hinweis MUST NOT Eingabe, Pause oder Beenden aufhalten und MUST NOT Werte ändern. Eine Übung mit offenem Hinweis klappt nicht zu.

#### Scenario: Wiederholungen vertippt
- **GIVEN** üblich sind 80 kg × 8 aus mindestens 8 Arbeitssätzen beendeter Trainings
- **WHEN** der Nutzer im laufenden Training 80 × 88 erfasst
- **THEN** steht unter dem Satz „Üblich sind hier 8 Wdh.“ mit „Korrigieren“ und „Stimmt so“, und 80 × 88 ist gespeichert

#### Scenario: Gewicht vertippt
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer 800 × 8 erfasst
- **THEN** steht unter dem Satz „Üblich sind hier 80 kg“

#### Scenario: Übliche Schwankung
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer 80 × 12, 90 × 8, einen Aufwärmsatz oder einen leichten Dropsatz erfasst
- **THEN** erscheint kein Hinweis, ebenso wenig bei nur 7 Vergleichswerten

#### Scenario: Derselbe Tippfehler zweimal
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer im selben Training zweimal 80 × 88 erfasst
- **THEN** steht unter beiden Sätzen der Hinweis

#### Scenario: Während der Eingabe
- **GIVEN** ein erfasster Satz mit 80 × 8 ohne Hinweis
- **WHEN** der Nutzer das Gewicht auf 85 ändert und dabei zuerst „8“ im Feld steht
- **THEN** erscheint weder während der Eingabe noch danach ein Hinweis

#### Scenario: Hinweis bleibt offen
- **GIVEN** eine vollständig erfasste Übung mit offenem Hinweis
- **WHEN** der Nutzer in einer anderen Übung weitermacht und das Training beendet, ohne zu antworten
- **THEN** bleibt die Übung bis zum Ende offen, das Training endet ohne Rückfrage zum Hinweis, der Satz zählt, und der Jahresrückblick fragt später nach

#### Scenario: Satz von Uhr oder Sperrbildschirm
- **GIVEN** ein auffälliger Satz, der auf der Uhr oder dem Sperrbildschirm erfasst wurde
- **WHEN** der Nutzer das Training auf dem iPhone öffnet
- **THEN** steht dort der Hinweis; Uhr und Sperrbildschirm zeigen keinen

### Requirement: Antwort auf den Hinweis

„Korrigieren“ SHALL das auffällige Feld fokussieren und seinen Wert markieren, bei zwei auffälligen Feldern das Gewicht. „Stimmt so“ SHALL dieselbe Bestätigung speichern wie der Jahresrückblick; sie gilt nur für genau diese Werte und verlässt das Gerät nicht. Scheitert das Speichern, MUST der Hinweis mit Fehlermeldung stehen bleiben.

#### Scenario: Korrigieren
- **GIVEN** ein Hinweis unter 80 × 88
- **WHEN** der Nutzer „Korrigieren“ tippt, „8“ eingibt und das Feld verlässt
- **THEN** ersetzt die 8 die markierte 88, und der Hinweis verschwindet

#### Scenario: Stimmt so
- **GIVEN** ein Hinweis unter 80 × 88, offline
- **WHEN** der Nutzer „Stimmt so“ tippt und die App neu startet
- **THEN** erscheint der Hinweis nicht wieder, und der Jahresrückblick des Jahres, in dem das Training begann, fragt nicht nach diesem Satz

#### Scenario: Anderer Wert nach der Bestätigung
- **GIVEN** 80 × 88 ist bestätigt
- **WHEN** der Nutzer den Satz auf 80 × 80 ändert
- **THEN** erscheint der Hinweis wieder

#### Scenario: Antwort im Jahresrückblick
- **GIVEN** ein fortgesetztes Training mit offenem Hinweis
- **WHEN** derselbe Satz im Jahresrückblick bestätigt wird
- **THEN** verschwindet der Hinweis im offenen Training

#### Scenario: Speichern scheitert
- **GIVEN** der lokale Speicher lehnt die Bestätigung ab
- **WHEN** der Nutzer „Stimmt so“ tippt
- **THEN** bleibt der Hinweis mit „Das ließ sich nicht speichern. Versuche es noch einmal.“ stehen, und der Satz ist unverändert

### Requirement: Hinweis bei großer Schrift und VoiceOver

Der Hinweis MUST bei großer Schrift umbrechen und seine Tasten stapeln, ohne abzuschneiden. VoiceOver MUST den Text als eigenes Element lesen und den üblichen Wert nach dem Erfassen ansagen.

#### Scenario: Große Schrift
- **GIVEN** ein Hinweis bei Textgröße 2,0 auf 320 pt
- **WHEN** das Training angezeigt wird
- **THEN** stehen „Korrigieren“ und „Stimmt so“ untereinander, und nichts läuft über

#### Scenario: VoiceOver
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer mit VoiceOver Satz 2 von Bankdrücken mit 80 × 88 erfasst
- **THEN** hört er „Bankdrücken: Satz 2 erfasst“ und „Üblich sind hier 8 Wiederholungen“, und die Tasten heißen „Satz 2 korrigieren“ und „Satz 2 stimmt so“

### Requirement: Tastatur bleibt beim Vervollständigen

Ein fokussiertes Zahlenfeld im Training MUST Fokus, Tastatur und Eingabeverbindung behalten, wenn sein Satz vollständig wird, seine Übung nicht mehr die aktive ist, eine Pause startet oder eine abgelaufene Pause in „bereit“ zurückkehrt. Das gilt in allen Farbwelten.

#### Scenario: Letzter Satz einer Übung
- **GIVEN** Satz 2 von 2 hat 80 kg, Satz 1 ist erfasst und das Wdh.-Feld von Satz 2 ist fokussiert
- **WHEN** der Nutzer „1“ tippt
- **THEN** ist die Tastatur sichtbar, das Feld hat eine Eingabeverbindung, und „2“ ergibt 12

#### Scenario: Pause startet automatisch
- **GIVEN** „Timer automatisch starten“ ist an und der Nutzer hat in Satz 1 „1“ ins Wdh.-Feld getippt
- **WHEN** er mit „weiter“ ins RIR-Feld desselben Satzes wechselt und die Pause startet
- **THEN** bleibt die Tastatur offen und das RIR-Feld hat eine Eingabeverbindung

#### Scenario: Abgelaufene Pause
- **GIVEN** eine Pause ist abgelaufen und der nächste Satz hat 80 kg
- **WHEN** der Nutzer „1“ ins Wdh.-Feld tippt und dann „weiter“ tippt
- **THEN** bleibt die Tastatur nach „1“ und nach „weiter“ offen, und die Pause steht danach bereit

#### Scenario: Gewicht und RIR
- **GIVEN** Satz 1 hat 12 Wiederholungen und das Kg-Feld ist fokussiert
- **WHEN** der Nutzer „1“, „2“, „,“ und „5“ tippt
- **THEN** bleibt die Tastatur durchgehend offen und 12,5 kg sind gespeichert

### Requirement: Satzzeit beim Abhaken

Wird ein Satz in einem aktiven Training vollständig, ob auf dem iPhone oder von der Uhr, MUST die App den Zeitpunkt als Satzzeit am Satz speichern, unabhängig von der Puls-Aufzeichnung. Wird der Satz wieder unvollständig, MUST die Satzzeit leer werden. Sätze früherer Trainings, in beendeten Trainings erfasste, beim Beenden mit Vorwerten gefüllte und vom KI-Assistenten angelegte Sätze MUST ohne Satzzeit bleiben; Änderungen durch den Assistenten MUST vorhandene Satzzeiten behalten.

#### Scenario: Satz im aktiven Training erfassen
- **GIVEN** ein aktives Training mit offenem Satz 1 von Bankdrücken
- **WHEN** der Nutzer um 18:02:10 die Wiederholungen einträgt und der Satz vollständig wird
- **THEN** trägt Satz 1 18:02:10 als Satzzeit

#### Scenario: Satz zurücknehmen
- **GIVEN** ein erfasster Satz mit Satzzeit
- **WHEN** der Nutzer ihn wieder öffnet
- **THEN** hat der Satz keine Satzzeit mehr

#### Scenario: Beendetes Training nachtragen
- **GIVEN** ein beendetes Training mit offenem Satz 3
- **WHEN** der Nutzer Satz 3 nachträglich vervollständigt
- **THEN** bleibt Satz 3 ohne Satzzeit

#### Scenario: Assistent ändert ein Training
- **GIVEN** ein beendetes Training, dessen Satz 1 eine Satzzeit trägt
- **WHEN** der Assistent die Wiederholungen von Satz 1 ändert und einen Satz 4 anlegt
- **THEN** behält Satz 1 seine Satzzeit und Satz 4 hat keine

### Requirement: Puls je Satz auswerten

Für ein Training mit Pulsreihe MUST die App Ø-, Max-Puls und Ø-Erholung und je Satz mit Satzzeit t Start (Minimum von max(t−120 s, vorige Satzzeit+15 s) bis t−10 s), Spitze (Maximum von t−30 s bis t+15 s), Anstieg und Erholung (Spitze minus Wert bei t+60 s) zeigen, je Übung die Mittelwerte. Liegt die nächste Satzzeit vor t+60 s, MUST „zu kurze Pause“ statt der Erholung stehen. Fehlt ein Wert, entfällt nur er; ohne Pulsreihe fehlt alles.

#### Scenario: Satzwerte
- **GIVEN** ein beendetes Training mit Pulsreihe; vor Satz 1 von Bankdrücken lag der Puls bei 98, beim Abhaken stieg er auf 148, 60 s danach lag er bei 115, der nächste Satz folgte nach 90 s
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile „♥ 98→148 · +50 · −33“

#### Scenario: Zu kurze Pause
- **GIVEN** wie oben, der nächste Satz wurde aber 59 s nach Satz 1 abgehakt
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile „♥ 98→148 · +50 · zu kurze Pause“
- **AND** bei genau 60 s Abstand zeigt sie die Erholung

#### Scenario: Abschnitt Puls
- **GIVEN** ein beendetes Training mit Pulsreihe der Apple Watch und zwei Übungen
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt der Abschnitt „Puls“ die Kurve mit einem Strich je abgehaktem Satz und einem Balken je Übung, „Ø-Puls“, „Max-Puls“, „Ø-Erholung“ und „Gemessen mit Apple Watch · 5-s-Werte“

#### Scenario: Kurzzeile je Übung
- **GIVEN** Bankdrücken hat drei Sätze mit Pulswerten
- **WHEN** der Nutzer das Training öffnet
- **THEN** steht unter dem Übungsnamen „Ø Start … · Ø Spitze … · Ø Anstieg +… · Ø Erholung −…“ mit den Mittelwerten der Sätze, die den jeweiligen Wert haben

#### Scenario: Satz am Trainingsbeginn
- **GIVEN** Satz 1 wurde 5 s nach Trainingsbeginn abgehakt
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile Spitze und Erholung, aber keinen Start und keinen Anstieg

#### Scenario: Ohne Pulsreihe
- **GIVEN** ein Training ohne Pulsreihe, dessen Sätze Satzzeiten tragen
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die App keinen Abschnitt „Puls“, keine Kurzzeilen und keine Pulsangaben in den Sätzen

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2,0 und ein Training mit Pulswerten
- **WHEN** der Nutzer das Training öffnet
- **THEN** steht die Pulsangabe in einer eigenen Zeile unter Gewicht × Wiederholungen, die Kurzzeile bricht um, und nichts läuft über

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist an
- **WHEN** der Fokus auf einen Satz mit Pulswerten fällt
- **THEN** liest VoiceOver „Startpuls 98, Spitze 148, Anstieg 50, Erholung 33“ und die Kurve nicht

### Requirement: Pulsreihe folgt dem geänderten Start

Ändert der Nutzer den Start eines Trainings mit Pulsreihe, MUST jeder Wert der Reihe seine Uhrzeit behalten, auf ganze 5-s-Intervalle genau: Ein früherer Start stellt leere Werte voran, ein späterer lässt die ersten Werte fallen.

#### Scenario: Start nachträglich ändern
- **GIVEN** ein beendetes Training von 18:00 mit Pulsreihe, Satz 1 um 18:30 mit Spitze 148
- **WHEN** der Nutzer den Start auf 17:50 setzt
- **THEN** zeigt Satz 1 weiter die Spitze 148, und die Reihe beginnt mit 10 min ohne Werte

### Requirement: Puls im Krafttraining abschaltbar

Die Cardio-Einstellungen MUST im Abschnitt „Puls“ den Schalter „Puls im Krafttraining aufzeichnen“ zeigen, je Konto auf dem Gerät gespeichert und ohne frühere Wahl an. Aus MUST die App keinen Puls am Training speichern; Live-Puls und Satzzeiten bleiben. Ausschalten während eines Trainings MUST die laufende Reihe verwerfen; Einschalten MUST ab diesem Zeitpunkt aufzeichnen, die Werte davor bleiben leer.

#### Scenario: Ohne frühere Wahl
- **GIVEN** ein Konto, das den Schalter nie geändert hat
- **WHEN** der Nutzer die Cardio-Einstellungen öffnet
- **THEN** ist „Puls im Krafttraining aufzeichnen“ an, darunter steht „Aus: Der Puls erscheint weiter live im Trainingskopf, gespeichert wird nichts, und Satzzeiten bleiben erhalten.“

#### Scenario: Aus
- **GIVEN** der Schalter ist aus und ein Gurt ist verbunden
- **WHEN** der Nutzer ein Training mit Sätzen beendet
- **THEN** zeigt der Kopf während des Trainings den Puls, das Training speichert keine Pulsreihe, und die Sätze tragen ihre Satzzeiten

#### Scenario: Während des Trainings ausschalten
- **GIVEN** die Aufzeichnung läuft seit 20 min
- **WHEN** der Nutzer den Schalter ausschaltet und das Training später beendet
- **THEN** speichert das Training keine Pulsreihe

#### Scenario: Während des Trainings einschalten
- **GIVEN** ein Training läuft seit 10 min mit ausgeschaltetem Schalter und verbundenem Gurt
- **WHEN** der Nutzer den Schalter einschaltet und das Training nach weiteren 30 min beendet
- **THEN** enthält die Reihe Werte für die letzten 30 min, die ersten 10 min sind leer

### Requirement: Energie je Einheit

Jede gespeicherte oder geänderte Einheit (Krafttraining und Cardio) MUST `energyKcal` (aktive Energie über dem Grundumsatz in aktiver Zeit, 0–20 000), `energyMethod` und bei Schätzungen `energyAlgorithm` `unit-energy-v1` tragen. Die erste verfügbare Methode MUST gelten: `manual`, `watch`, `imported`, `power`, `heartRate`, `speed`, `met`. App und Server MUST gleich schätzen (Fixture `unit-energy.json`), netto wie „Netto-Energie des Sports“, gerundet auf ganze kcal.

#### Scenario: Krafttraining ohne Uhr
- **GIVEN** ein Mann, 35 Jahre, 180 cm, Check-in 80 kg, und ein Krafttraining über 58 Minuten mit Gurt
- **WHEN** die App das Training beendet
- **THEN** speichert sie 200 kcal mit Methode `met` (3,5 MET) und Algorithmus `unit-energy-v1`

#### Scenario: Profil unvollständig
- **GIVEN** Check-in 80 kg, aber kein Geburtsdatum
- **WHEN** ein Krafttraining über 58 Minuten gespeichert wird
- **THEN** gilt als Grundumsatz 1 kcal je kg und Stunde, und die Energie ist 193 kcal mit Methode `met`

#### Scenario: Gewicht fehlt
- **GIVEN** kein Check-in mit Gewicht am oder vor dem Tag der Einheit
- **WHEN** eine Einheit gespeichert wird
- **THEN** bleiben `energyKcal` und `energyMethod` leer

#### Scenario: Änderung rechnet die Schätzung neu
- **GIVEN** ein beendetes Krafttraining mit Methode `met`
- **WHEN** der Nutzer den Start um 10 Minuten verschiebt
- **THEN** rechnet die App die Energie mit der neuen Dauer neu; eine Energie mit Methode `watch` bliebe unverändert

#### Scenario: Grenzwerte und Rückfälle
- **GIVEN** die Fixture mit jeder Methode, 50/200 W, 50/100/134 m/min, genau 80 % Pulsabdeckung, Netto 0, Pausen und fehlenden Profilangaben
- **WHEN** App und Server sie rechnen
- **THEN** liefern beide für jeden Fall dieselbe Energie und Methode

### Requirement: Energie in der Krafttraining-Zusammenfassung

Die Zusammenfassung eines beendeten Krafttrainings MUST die Energie in der Unterzeile nach der Dauer als „≈ N kcal aktiv“ zeigen, bei Methode `watch` ohne „≈“. Bei Methode `met` MUST unter der Kennzahlenreihe die Erklärung „Aktive Energie geschätzt aus Trainingsdauer und Körpergewicht. Mit Apple Watch wird sie gemessen.“ stehen. Ohne Energie und ohne Körpergewicht am Tag MUST dort „Gewicht fehlt für die Schätzung“ stehen. Die Kennzahlenreihe MUST dreispaltig bleiben.

#### Scenario: Geschätzte Energie
- **GIVEN** ein beendetes Krafttraining über 58 Minuten mit 200 kcal Methode `met`
- **WHEN** der Nutzer die Zusammenfassung öffnet
- **THEN** zeigt die Unterzeile „· 58 min · ≈ 200 kcal aktiv“, darunter steht die Erklärung, und VoiceOver liest „etwa 200 Kilokalorien aktiv, geschätzt aus Trainingsdauer und Körpergewicht“

#### Scenario: Ohne Gewicht
- **GIVEN** ein beendetes Krafttraining ohne Energie und ohne Check-in-Gewicht
- **WHEN** der Nutzer die Zusammenfassung öffnet
- **THEN** fehlt die Energie in der Unterzeile, und unter der Kennzahlenreihe steht „Gewicht fehlt für die Schätzung“

#### Scenario: Große Schrift
- **GIVEN** Textgröße 1,0, 1,3 oder 2,0
- **WHEN** die Zusammenfassung mit Energie und Erklärung erscheint
- **THEN** bricht der Text um und nichts läuft über

### Requirement: Energie der Uhr im Krafttraining

Liefert die Uhr in einem aktiven Krafttraining Energie, MUST die App sie nach der Zählregel aus `cardio` zählen, unabhängig von „Puls im Krafttraining aufzeichnen“. Der Kopf MUST dann „♥ N bpm · M kcal“ zeigen, ohne verbundene Uhr nur „M kcal“; mit Gurt oder ohne Pulsquelle bleibt er unverändert. Beim Beenden MUST das Training `energyMethod = watch` mit der gezählten Energie auf ganze kcal tragen, außer bei `manual` und in den Fällen von „Uhrenergie im fortgesetzten Training“.

#### Scenario: Kopf mit Uhr
- **GIVEN** ein aktives Training mit der Uhr als Quelle, Puls 118 und gezählten 164 kcal
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf neben der Laufzeit „118 bpm · 164 kcal“, und VoiceOver liest „Puls 118 Schläge pro Minute, Energie 164 Kilokalorien“

#### Scenario: Uhr nicht erreichbar
- **GIVEN** ein aktives Training mit gezählten 164 kcal, und die Uhr gilt nicht mehr als verbunden
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf „164 kcal“ ohne Puls, bis neue Werte kommen

#### Scenario: Gurt im Krafttraining
- **GIVEN** ein aktives Training mit verbundenem Gurt und 128 bpm
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf nur „128 bpm“ ohne Energie

#### Scenario: Training mit Uhr beendet
- **GIVEN** ein aktives Training über 58 Minuten mit gezählten 239,6 kcal der Uhr
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert die App 240 kcal mit Methode `watch` ohne Algorithmus, und die Zusammenfassung zeigt „240 kcal aktiv“ ohne „≈“

#### Scenario: Aufzeichnung aus
- **GIVEN** „Puls im Krafttraining aufzeichnen“ ist aus, und die Uhr liefert in einem Training 90 kcal
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert die App keine Pulsreihe, aber 90 kcal mit Methode `watch`

### Requirement: Uhrenergie im fortgesetzten Training

Ein fortgesetztes Training MUST ab seiner Uhrenergie weiterzählen und dabei nur den Zuwachs der Uhr nach dem Fortsetzen zählen. Trug es vorher Energie, die nicht von der Uhr stammt, MUST sie beim Beenden bleiben; eine Schätzung gilt dann für die ganze Dauer.

#### Scenario: Fortgesetztes Training
- **GIVEN** ein beendetes Training mit 200 kcal Methode `watch`
- **WHEN** der Nutzer es fortsetzt, die Uhr 40 kcal misst und er es erneut beendet
- **THEN** speichert die App 240 kcal mit Methode `watch`

#### Scenario: Uhr führt ihre Sitzung nach dem Fortsetzen weiter
- **GIVEN** ein beendetes Training mit 200 kcal Methode `watch`, und der letzte Stand der Uhr vor dem Ende lautete 200 kcal
- **WHEN** der Nutzer es fortsetzt, die Uhr ihre Sitzung weiterführt und 240 kcal meldet und er es erneut beendet
- **THEN** zählt die App nur den Zuwachs von 40 kcal und speichert 240 kcal mit Methode `watch`

#### Scenario: Fortgesetztes Training mit Schätzung
- **GIVEN** ein beendetes Training mit geschätzter Energie (Methode `met`)
- **WHEN** der Nutzer es fortsetzt, die Uhr 40 kcal misst und er es erneut beendet
- **THEN** zeigt der Kopf 40 kcal, und die App speichert eine Schätzung über die ganze Dauer statt der 40 kcal der Uhr

### Requirement: Vorschlag als Vorwert

Ist „Vorschläge als Vorwerte“ an, SHALL das laufende Training beim Öffnen und nach jeder Blockänderung je Übung die Empfehlung der Trainingsanalyse rechnen (3 Monate, `today` = lokaler Starttag, nur abgeschlossene Trainings, lokal und offline). Offene Arbeitssätze, deren Vorwert-Gewicht dem Topgewicht der Vorwertquelle entspricht oder die keinen Vorwert haben, MUST vorgeschlagenes Gewicht und Wiederholungen als Platzhalter zeigen; fehlt ein Teil, bleibt dort der Vorwert.

#### Scenario: Vorschlag in den Arbeitssätzen
- **GIVEN** ein Training aus einem Plan mit Bankdrücken, die letzte Einheit war 3 × 12 bei 90 kg, und beide Schalter sind an
- **WHEN** das Training geöffnet wird
- **THEN** zeigen die Arbeitssätze die Platzhalter 92,5 und 6, unter Satz 1 steht „zuletzt 90 × 12“, und Abhaken von Satz 1 speichert 92,5 kg × 6

#### Scenario: Ausnahmen bei den Sätzen
- **GIVEN** Bankdrücken mit zwei Aufwärmsätzen, drei Arbeitssätzen mit Vorwert 90 kg und einem Back-off-Satz mit Vorwert 70 kg, Satz 2 ist mit 85 kg × 10 eingetragen, die Empfehlung ist 92,5 kg × 6
- **WHEN** das Training angezeigt wird
- **THEN** zeigen Satz 1 und 3 die Platzhalter 92,5 und 6, Aufwärmsätze und Back-off-Satz behalten ihre Vorwerte, und Satz 2 bleibt 85 kg × 10

#### Scenario: Reizwechsel und fehlende Empfehlung
- **GIVEN** für Kniebeuge lautet die Empfehlung „Reiz wechseln“, und für Rudern gibt es zu wenige Daten für eine Empfehlung
- **WHEN** das Training angezeigt wird
- **THEN** zeigen beide Übungen die Werte vom letzten Mal als Platzhalter, und nur Kniebeuge zeigt eine Hinweiszeile

#### Scenario: Schalter aus
- **GIVEN** „Vorschläge als Vorwerte“ ist aus
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Platzhalter die Werte vom letzten Mal, es gibt keine Hinweiszeile, und die Trainingsanalyse zeigt die Empfehlung weiterhin

#### Scenario: Gewichtseinheit lb
- **GIVEN** die Gewichtseinheit ist lb, und die Empfehlung ist 92,5 kg × 6
- **WHEN** das Training angezeigt wird
- **THEN** zeigen Platzhalter und Hinweiszeile das Gewicht in lb

### Requirement: Hinweiszeile zum Vorschlag

Ist zusätzlich „Vorschlag-Hinweis anzeigen“ an, SHALL über Aufwärmhinweis und Spaltenköpfen eine nicht tippbare Zeile im Stil des Aufwärmhinweises stehen: „Vorschlag: 92,5 kg × 6“ fett, dahinter „ · “ und die Begründung ohne den Wert. Bei „Reiz wechseln“ steht nur die Begründung. Die Zeile wächst wie die Satzzeilen höchstens 1,5-fach, MUST bei großer Schrift umbrechen statt abzuschneiden, und VoiceOver MUST sie als ein Element lesen.

#### Scenario: Hinweis bei Gewichtssteigerung
- **GIVEN** die Empfehlung für Bankdrücken ist 92,5 kg × 6 nach 3 × 12 bei 90 kg
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 92,5 kg × 6 · Oberes Ende von 6–12 Wdh. in allen Sätzen erreicht.“

#### Scenario: Hinweis bei Schlafbremse
- **GIVEN** die Schlafbremse hält Bankdrücken nach einer Nacht mit 340 Minuten bei 90 kg × 12
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 90 kg × 12 · Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“

#### Scenario: Nur der Hinweis aus
- **GIVEN** „Vorschläge als Vorwerte“ ist an und „Vorschlag-Hinweis anzeigen“ ist aus
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Platzhalter den Vorschlag, und es gibt keine Hinweiszeile

#### Scenario: Größte Schrift
- **GIVEN** die größte Barrierefreiheits-Schriftgröße
- **WHEN** die Hinweiszeile erscheint
- **THEN** bricht sie um, ohne abgeschnitten zu werden oder Satzzeilen zu überdecken, und VoiceOver liest sie als ein Element

#### Scenario: Hinweis bei Erholungsbremse
- **GIVEN** die Erholungsbremse hält Bankdrücken bei 90 kg × 12
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 90 kg × 12 · Gewicht halten: Ruhepuls 62 bpm (Schnitt 56) und HRV 38 ms (Schnitt 52) deutlich schlechter als dein Schnitt.“

### Requirement: Ziel des Plans im Training

Ein laufendes Training aus einem Plan SHALL unter dem Übungsnamen das Wiederholungsziel des Plans als „Ziel 3 × 8–10“ zeigen, unabhängig von den Schaltern für Vorschläge. Es folgt dem aktuellen Stand des Plans; Blöcke und Sätze bleiben unverändert. VoiceOver MUST es als ein Element lesen.

#### Scenario: Training aus einem Plan mit Ziel
- **GIVEN** ein Plan mit 3 Arbeitssätzen Bankdrücken und Ziel 8–10, „Vorschläge als Vorwerte“ ist aus
- **WHEN** der Nutzer ein Training daraus startet
- **THEN** steht unter „Bankdrücken“ „Ziel 3 × 8–10“, und VoiceOver liest „Ziel 3 mal 8 bis 10 Wiederholungen“

#### Scenario: Ziel während des Trainings ändern
- **GIVEN** das laufende Training mit „Ziel 3 × 8–10“
- **WHEN** das Ziel im Plan auf 6–8 geändert wird
- **THEN** zeigt das Training „Ziel 3 × 6–8“, und seine Sätze bleiben unverändert

#### Scenario: Kein Ziel
- **WHEN** das Training keinen Plan hat, der Plan fehlt oder die Übung zugeklappt oder beendet ist
- **THEN** zeigt die Übung kein Ziel

### Requirement: Schalter für Vorschläge im Trainingsmenü

Das Trainingsmenü SHALL nach „Aufwärmhinweis“ und vor „Details in Live-Aktivität“ den Schalter „Vorschläge als Vorwerte“ mit dem Untertitel „Aus: Werte vom letzten Mal; Vorschläge nur in der Trainingsanalyse“ zeigen und nur bei eingeschaltetem Zustand darunter „Vorschlag-Hinweis anzeigen“. Ein Umschalten MUST sofort auf offene Platzhalter und Hinweiszeile wirken.

#### Scenario: Hinweis-Schalter ausgeblendet
- **GIVEN** das Trainingsmenü ist offen und beide Schalter sind an
- **WHEN** der Nutzer „Vorschläge als Vorwerte“ ausschaltet
- **THEN** verschwindet „Vorschlag-Hinweis anzeigen“, und Platzhalter und Hinweiszeile zeigen sofort den Stand ohne Vorschlag

#### Scenario: VoiceOver
- **GIVEN** das Trainingsmenü ist offen
- **WHEN** VoiceOver die neuen Schalter erreicht
- **THEN** liest es sie als Schalter mit Titel und Wert

### Requirement: Pause von der Uhr anpassen

Läuft oder steht der Pausentimer des aktiven Trainings und folgt noch ein offener Satz, SHALL die Uhr „−15 s“ und „+15 s“ auf der Hauptseite und „Pause beenden“ auf der Steuerseite anbieten; „Satz erledigt“ erscheint erst nach der Pause. Die Befehle MUST wie die Tasten des Pausentimers am iPhone wirken und Befehle mit fremder Session-ID oder ohne laufenden bzw. stehenden Timer verwerfen. Ohne erreichbares iPhone MUST alle drei deaktiviert sein.

#### Scenario: Pause verlängern
- **GIVEN** ein aktives Training, der Pausentimer läuft mit 1:00 Restzeit
- **WHEN** der Nutzer auf der Uhr „+15 s“ tippt
- **THEN** zeigen iPhone und Uhr 1:15 Restzeit

#### Scenario: Pause beenden
- **GIVEN** ein aktives Training, der Pausentimer läuft, nächster offener Satz mit Vorwert
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Pause beenden“ tippt
- **THEN** ist der Timer am iPhone beendet wie nach ✕, und die Uhr zeigt die Hauptseite mit „Satz erledigt“

#### Scenario: Angehaltener Timer
- **GIVEN** der Pausentimer steht am iPhone mit 0:45 Restzeit
- **WHEN** die Uhr die Pause zeigt
- **THEN** steht 0:45 in Sekundärfarbe mit „Angehalten“, und „−15 s“ setzt die Restzeit auf 0:30

#### Scenario: Pausentimer nach dem letzten Satz
- **GIVEN** „Timer automatisch starten“ ist an
- **WHEN** der Nutzer am iPhone den letzten offenen Satz erfasst und der Pausentimer startet
- **THEN** zeigt die Uhr „Alle Sätze erledigt“ mit „Training beenden“, ohne Restzeit und ohne „−15 s“ und „+15 s“

#### Scenario: Befehl für ein anderes Training
- **GIVEN** die Uhr sendet „+15 s“ mit der Session-ID eines beendeten Trainings
- **WHEN** das iPhone den Befehl empfängt
- **THEN** bleibt der Pausentimer des aktiven Trainings unverändert

#### Scenario: Ungültige Verschiebung
- **GIVEN** ein aktives Training mit laufendem Pausentimer
- **WHEN** das iPhone einen Befehl `adjustRest` mit 60 s statt ±15 s empfängt
- **THEN** verwirft es den Befehl, und die Restzeit bleibt unverändert

### Requirement: Fußzeile der Uhr im Krafttraining

Die Hauptseite der Uhr SHALL im Krafttraining unten den Puls und die vom iPhone nach der Zählregel gezählte Uhrenergie zeigen; ohne Uhrenergie MUST nur der Puls stehen, nie eine Schätzung. Das iPhone MUST die Energie auf ganze kcal gerundet und höchstens alle 10 s neu an die Uhr senden.

#### Scenario: Puls und Energie
- **GIVEN** ein aktives Training mit Puls 128 und gezählten 164 kcal der Uhr
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** steht unten „128“ und „164 kcal“, und VoiceOver liest „Puls 128, 164 Kilokalorien“

#### Scenario: Ohne Uhrenergie
- **GIVEN** ein aktives Training, die Uhr hat keine Energie geliefert, und die App schätzt den Verbrauch
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** steht unten nur der Puls

#### Scenario: Drosselung
- **GIVEN** die Uhr hat vor 4 s „164 kcal“ erhalten
- **WHEN** die gezählte Energie auf 166 kcal steigt
- **THEN** sendet das iPhone den neuen Wert erst 10 s nach dem vorigen

### Requirement: Werte mit der Krone einstellen

In „Satz bereit“ MUST die Digital Crown das Wertfeld mit Fokus in Rasten einstellen: Gewicht in 0,5 kg (Pfund-Konto 1 lb) von 0 bis 10000 kg, Wiederholungen in 1 von 1 bis 10000. Der Fokus SHALL auf „Wdh.“ liegen, fehlt ein Pflichtwert auf dem ersten fehlenden; Antippen wechselt ihn. „Satz erledigt“ MUST gedämpft sein, bis die Pflichtwerte der Übungsart stehen, das iPhone erreichbar ist und kein Befehl aussteht. Die Uhr hält Werte nur im Arbeitsspeicher.

#### Scenario: Grenze
- **GIVEN** „Wdh.“ steht auf 1
- **WHEN** der Nutzer die Krone weiter nach unten dreht
- **THEN** bleibt der Wert 1, statt „zuletzt …“ steht 2 s lang „Mindestens 1 Wdh.“, und VoiceOver sagt den Hinweis an; entsprechend „Mindestens 0 kg“, „Höchstens 10000 kg“ und „Höchstens 10000 Wdh.“, im Pfund-Konto „Mindestens 0 lbs“ und „Höchstens 22046 lbs“

#### Scenario: Start zwischen zwei Stufen
- **GIVEN** das Gewicht startet bei 81,25 kg
- **WHEN** der Nutzer die Krone um eine Raste nach oben bzw. nach unten dreht
- **THEN** zeigt „Kg“ 81,5 bzw. 81

#### Scenario: Pfund-Konto
- **GIVEN** das Konto zeigt Gewichte in Pfund
- **WHEN** der Nutzer „Lbs“ auf der Uhr auf 176 stellt und „Satz erledigt“ tippt
- **THEN** zeigt das iPhone in diesem Satz 176 lbs

#### Scenario: Übung ohne Gewicht
- **GIVEN** der nächste offene Satz gehört zu Klimmzügen (nur Körpergewicht) mit Vorwert 10 Wdh.
- **WHEN** die Uhr den Satz zeigt
- **THEN** steht „zuletzt 10 Wdh.“ über einem breiten Feld „Wdh.“ mit 10, das immer die Krone hat

#### Scenario: Zusatzgewicht und Unterstützung
- **GIVEN** der nächste offene Satz gehört zu Dips mit Zusatzgewicht und Vorwert 10 × 8
- **WHEN** die Uhr den Satz zeigt
- **THEN** stehen „zuletzt 10 × 8“, „+Kg“ mit 10 und „Wdh.“ mit 8, und „Satz erledigt“ bleibt auch mit leerem „+Kg“ verfügbar; eine unterstützte Übung zeigt „Unterst. Kg“, dort ist das Gewicht Pflicht

#### Scenario: Große Schrift
- **GIVEN** die Uhr nutzt eine Bedienungshilfen-Schriftgröße
- **WHEN** sie „Satz bereit“ zeigt
- **THEN** stehen die Felder untereinander in voller Breite, die Krone scrollt die Seite, bis der Nutzer ein Feld antippt, erneutes Antippen gibt sie dem Scrollen zurück, und weder Werte noch „Satz erledigt“ sind abgeschnitten

#### Scenario: Abgedunkelt
- **GIVEN** der Nutzer hat „Wdh.“ auf 7 gedreht
- **WHEN** die Uhr sich abdunkelt und wieder aufhellt
- **THEN** waren die Werte gedimmt, ohne Umrandung, Knopf und Seitenpunkte, die Krone änderte nichts, und danach steht weiter 7

#### Scenario: iPhone nicht erreichbar
- **GIVEN** das iPhone ist nicht erreichbar
- **WHEN** der Nutzer auf der Uhr Werte dreht
- **THEN** ändern sich die Werte, „iPhone nicht erreichbar“ steht in der Kopfzeile, und „Satz erledigt“ bleibt gedämpft, bis das iPhone wieder erreichbar ist

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist an und der nächste offene Satz zeigt 82,5 kg × 7
- **WHEN** der Nutzer die Felder ansteuert und nach oben wischt
- **THEN** liest VoiceOver „Gewicht, 82,5 Kilogramm“ bzw. „Wiederholungen, 7“, eine Wischgeste ändert den Wert um eine Stufe, ein leeres Feld heißt „kein Wert“, und ein gedämpftes „Satz erledigt“ gilt als nicht verfügbar

#### Scenario: Neustart der Watch-App
- **GIVEN** der Nutzer hat auf der Uhr Werte gedreht, aber nicht abgehakt
- **WHEN** die Watch-App neu startet
- **THEN** zeigt sie die Startwerte des iPhones

### Requirement: Letzte Änderung gilt zwischen Uhr und iPhone

Je Satz MUST die jüngere Änderung von Gewicht und Wiederholungen gelten, ohne Dialog: Liegt eine Änderung am iPhone nach der letzten Drehung auf der Uhr, übernimmt die Uhr die Werte des iPhones und das iPhone behält sie; liegt die Drehung danach, gelten die Werte der Uhr. Bei gleicher Zeit gilt das iPhone. Einen schon erfassten Satz MUST ein Befehl der Uhr nur mit einer neueren Drehung ändern; er bleibt erfasst und behält seine Satzzeit.

#### Scenario: Gleichzeitig am iPhone geändert
- **GIVEN** der Nutzer hat auf der Uhr „Wdh.“ auf 7 gedreht
- **WHEN** er danach am iPhone im selben Satz 9 Wdh. einträgt und auf der Uhr „Satz erledigt“ tippt
- **THEN** zeigt die Uhr 9, und das iPhone trägt 9 Wdh. ein

#### Scenario: Drehung nach der iPhone-Änderung
- **GIVEN** der Nutzer hat am iPhone im nächsten offenen Satz 9 Wdh. eingetragen
- **WHEN** er danach auf der Uhr „Wdh.“ auf 7 dreht und „Satz erledigt“ tippt
- **THEN** trägt das iPhone 7 Wdh. ein

#### Scenario: Erfasster Satz mit neuerer Drehung
- **GIVEN** der Nutzer hat einen Satz am iPhone mit 80 × 8 erfasst, die Uhr zeigt ihn noch
- **WHEN** er danach auf der Uhr „Wdh.“ auf 7 dreht und „Satz erledigt“ tippt
- **THEN** trägt der Satz 80 × 7, bleibt erfasst und behält seine Satzzeit

#### Scenario: Erfasster Satz ohne neuere Drehung
- **GIVEN** der Nutzer hat einen Satz am iPhone erfasst, die Uhr zeigt ihn noch ohne oder mit älterer Drehung
- **WHEN** er auf der Uhr „Satz erledigt“ tippt
- **THEN** ändert sich am iPhone nichts

#### Scenario: Laufende Eingabe am iPhone
- **GIVEN** der Nutzer tippt im nächsten offenen Satz am iPhone noch, die Werte sind schon vollständig gespeichert
- **WHEN** er auf der Uhr „Satz erledigt“ tippt
- **THEN** endet die Eingabe am iPhone wie beim Verlassen des Feldes, und für die Werte gilt die jüngere Änderung

### Requirement: Kronen-Eingabe zwischen App-Versionen

Die Uhr MUST Werte nur senden, wenn das iPhone die Werte-Eingabe anbietet; sonst zeigt sie „Satz bereit“ wie ohne Krone. Das iPhone MUST „Satz erledigt“ ohne Werte wie bisher mit den Vorwerten ausführen. Der Vertrag zwischen Uhr und iPhone bleibt bei Schema 1, ohne neuen Befehlswert.

#### Scenario: Ältere Uhr
- **GIVEN** eine Watch-App ohne Kronen-Eingabe und ein iPhone mit ihr
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** füllt das iPhone die leeren Felder mit den Vorwerten wie bisher, ohne Datenverlust

#### Scenario: Älteres iPhone
- **GIVEN** eine Watch-App mit Kronen-Eingabe und ein iPhone ohne sie
- **WHEN** die Uhr „Satz bereit“ zeigt
- **THEN** zeigt sie „Ziel 80 kg × 8“ bzw. „Werte am iPhone eintragen“ ohne Wertfelder und sendet keine Werte

### Requirement: Satzmenü bei laufender Eingabe

Tippt der Nutzer die Satznummer, während ein Zahlenfeld im Training den Fokus hat, SHALL sich das Satzmenü öffnen und offen bleiben, auch am letzten Satz einer ganz nach unten gescrollten Übung. Solange es offen ist, MUST das Feld Fokus, Tastatur und Eingabeverbindung behalten. Wählt der Nutzer einen Eintrag, MUST die App zuerst den Text des Feldes speichern und die Tastatur schließen.

#### Scenario: Menü am letzten Satz bei offener Tastatur
- **GIVEN** Satz 1 und 2 von 3 sind erfasst, das Kg-Feld von Satz 3 ist bei offener Tastatur fokussiert und die Liste steht am Ende
- **WHEN** der Nutzer auf die Satznummer „3“ tippt
- **THEN** bleibt das Satzmenü offen, und das Kg-Feld hat weiter Fokus, Tastatur und Eingabeverbindung

#### Scenario: Eintrag beendet die Eingabe
- **GIVEN** im Wdh.-Feld von Satz 3 steht getippt 8 bei offener Tastatur, das Satzmenü von Satz 3 ist offen
- **WHEN** der Nutzer „Dropsatz“ wählt
- **THEN** ist Satz 3 ein Dropsatz mit 8 Wiederholungen, kein Feld hat den Fokus und die Tastatur ist geschlossen

#### Scenario: Menü ohne Auswahl schließen
- **GIVEN** das Kg-Feld von Satz 3 ist fokussiert und das Satzmenü von Satz 3 ist offen
- **WHEN** der Nutzer erneut auf die Satznummer tippt
- **THEN** ist das Menü geschlossen und das Kg-Feld hat weiter Fokus und Eingabeverbindung

### Requirement: Vorschlag „Halten“ im Training

Die Vorschläge im laufenden Training MUST das Körperziel wie die Trainingsanalyse berücksichtigen. Die Empfehlung „Halten“ SHALL Gewicht und Wiederholungen wie „Gewicht halten“ als Platzhalter einsetzen; die Hinweiszeile nennt ihre Begründung ohne den Wert.

#### Scenario: Halten im Cut
- **GIVEN** das aktive Körperziel ist Cut, die letzte Einheit Rudern war 3 × 8 bei 60 kg im Bereich 6–12, und „Vorschläge als Vorwerte“ ist an
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Arbeitssätze die Platzhalter 60 und 8, bei der Gewichtseinheit lb das Gewicht in lb

#### Scenario: Hinweis beim Halten
- **GIVEN** die Empfehlung für Rudern ist „Halten“ im Cut mit 60 kg × 8 im Bereich bzw. mit 25 kg × 10 nach einem leichten Rückgang
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 60 kg × 8 · Im Cut: halten. Mehr Wdh. sind ein Plus.“ bzw. „Vorschlag: 25 kg × 10 · Im Cut ist ein leichter Rückgang normal.“

### Requirement: Haken schließt getippten Satz ab

Hat eine laufende Tastatureingabe einen Satz vollständig gemacht und würde kein angezeigter Platzhalter ein leeres Feld füllen, SHALL ein Tipp auf sein Statusfeld das Feld verlassen und den Satz wie ein Feldwechsel erfassen: genau einmal Haptik, Ansage, Haken, Tönung und Pausenvorwahl. VoiceOver MUST das Statusfeld dann als Taste „Satz n, abhaken“ lesen. Ein zweiter Tipp innerhalb von 500 ms öffnet den Satz nicht wieder.

#### Scenario: Abhaken ohne Zeilenwechsel
- **GIVEN** Satz 1 hat keinen Vorwert, der Nutzer tippt 50 ins Kg-Feld und 8 ins Wdh.-Feld und bleibt im Wdh.-Feld
- **WHEN** er auf das Statusfeld von Satz 1 tippt
- **THEN** ist Satz 1 mit 50 kg × 8 erfasst, kein Feld hat den Fokus, die Tastatur ist geschlossen und die Rückmeldung kommt genau einmal

#### Scenario: Platzhalter im leeren Feld hat Vorrang
- **GIVEN** Klimmzüge mit optionalem Zusatzgewicht, Satz 1 zeigt den Vorwert 10 kg × 8, der Nutzer tippt 10 ins Wdh.-Feld und bleibt dort
- **WHEN** er auf das Statusfeld tippt
- **THEN** übernimmt Satz 1 die 10 kg aus dem Platzhalter und ist mit 10 kg × 10 erfasst

### Requirement: Vergleich und Ausblick in der Zusammenfassung

Die Zusammenfassung SHALL je Übung den besten Satz mit dem letzten Mal vergleichen und ohne Vorwert „erstes Mal“ zeigen. Ein Rückgang MUST neutral erscheinen. Rekorde einer Übung MUST in einer Karte stehen. Bei eingeschaltetem „Vorschläge als Vorwerte“ SHALL „Nächstes Mal“ die Empfehlung der Trainingsanalyse ohne Bremsen nennen; ohne ausreichende Daten fehlt sie.

#### Scenario: Vergleich je Übung
- **GIVEN** Kniebeugen am 10. Oktober mit 125 kg × 6 und heute mit 130 kg × 6
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt „Im Vergleich zum letzten Mal“ „Kniebeugen“ mit „130 kg × 6“, „zuletzt 125 kg × 6 · 10. Okt.“ und „↑ +5 kg“, und VoiceOver liest die Zeile als ein Element

#### Scenario: Rückgang
- **GIVEN** eine Übung zuvor mit 40 kg × 10 und heute mit 40 kg × 9
- **WHEN** die Zusammenfassung erscheint
- **THEN** steht „↓ −1 Wdh.“ in Sekundärtext, nicht rot

#### Scenario: Gewichte in lbs
- **GIVEN** die Kontoeinheit lbs, zuvor 100 kg × 5 und heute 102,5 kg × 5
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen 225,97 lbs, 220,46 lbs und als Änderung deren Differenz +5,51 lbs

#### Scenario: Drei Rekorde einer Übung
- **GIVEN** Kniebeugen erreichen heute Rekorde bei Gewicht, 1RM und Volumen
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen sie in einer Karte „Kniebeugen · neuer Rekord“ in der Reihenfolge Gewicht, 1RM, Volumen

#### Scenario: Ausblick nach kurzer Nacht
- **GIVEN** drei Trainings Bankdrücken, zuletzt heute 90 kg × 12 nach 5 h Schlaf, „Vorschläge als Vorwerte“ ist an
- **WHEN** die Zusammenfassung erscheint
- **THEN** nennt „NÄCHSTES MAL“ „92,5 kg × 6“ mit „Gewicht erhöhen“, nicht „Gewicht halten“

#### Scenario: Kein Ausblick
- **GIVEN** „Vorschläge als Vorwerte“ ist aus, die Übung hat zu wenig Daten oder die Analyse scheitert
- **WHEN** die Zusammenfassung erscheint
- **THEN** fehlt „NÄCHSTES MAL“, alle anderen Teile erscheinen

#### Scenario: Große Schrift
- **GIVEN** 320 pt Breite und Textgröße 2
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen die Werte unter dem Übungsnamen, nichts wird abgeschnitten, und „Fertig“ ist ohne Scrollen erreichbar

#### Scenario: Ausblick trotz Erholungsbremse
- **GIVEN** heute hielt die Erholungsbremse das Gewicht bei Bankdrücken
- **WHEN** die Zusammenfassung erscheint
- **THEN** nennt „NÄCHSTES MAL“ „Gewicht erhöhen“

### Requirement: Cardio-Block im Training starten

Ein offener Cardio-Block eines aktiven Trainings SHALL neben dem Haken „Starten“ anbieten; es öffnet das vorausgefüllte Start-Sheet, das Training bleibt aktiv. Läuft die Einheit des Blocks, SHALL die Zeile Dauer und „Öffnen“ zeigen. Durch eine Einheit erledigt SHALL sie deren Dauer und Ø-Puls nennen und die Einheit öffnen. Beendete Trainings MUST NOT „Starten“ zeigen. Bis Textgröße 2,0 MUST nichts überlaufen.

#### Scenario: Block starten und beenden
- **GIVEN** ein aktives Training aus „Push“ mit „Crosstrainer · 5 min“
- **WHEN** der Nutzer „Starten“ tippt, im Start-Sheet startet und die Einheit nach 5:12 beendet
- **THEN** zeigt die App wieder das Training, der Block ist erledigt mit „5:12“, und ein Tipp darauf öffnet die Einheit

#### Scenario: Andere Einheit läuft
- **GIVEN** eine laufende Cardio-Einheit, die nicht aus diesem Block stammt
- **WHEN** der Nutzer am Block „Starten“ tippt
- **THEN** öffnet die App die laufende Einheit statt eine zweite zu starten

### Requirement: Geschätzte Energie ohne Cardio-Zeit

Die geschätzte Energie eines Krafttrainings MUST die aktive Zeit der Cardio-Einheiten in seinem Zeitraum nicht mitzählen; überlappende Einheiten zählen einmal, beim Beenden auch die laufende. Gemessene und eingegebene Energie MUST unverändert bleiben. App und Server MUST gleich rechnen (Fixture).

#### Scenario: Cardio im Krafttraining
- **GIVEN** ein Krafttraining von 60 min ohne Uhr und darin eine Cardio-Einheit von 20 min mit 5 min Pause
- **WHEN** der Nutzer das Training beendet
- **THEN** schätzt die App die Energie für 45 min

#### Scenario: Energie der Uhr
- **GIVEN** dasselbe Training mit gezählten 180 kcal der Uhr
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert es 180 kcal mit Methode `watch`

### Requirement: Satz auf Zeit oder Strecke eintragen

Übungen auf Zeit SHALL das Feld „Sek.“ zeigen, mit Gewicht zusätzlich „+Kg“ bzw. „+Lbs“; Tragen SHALL „Kg“ bzw. „Lbs“, „Meter“ und „Sek.“ zeigen. Dauer MUST ganze Sekunden von 1 bis 7.200, Strecke ganze Meter von 1 bis 10.000 annehmen. RIR und Aufwärmhinweis entfallen. Außerhalb der Felder steht die Dauer als „45 s“ und ab 60 Sekunden als „1:30 min“, die Strecke als „40 m“.

#### Scenario: Unterarmstütz eintragen
- **GIVEN** ein laufendes Training mit Unterarmstütz
- **WHEN** der Nutzer im ersten Satz 90 einträgt
- **THEN** ist der Satz erfasst, und die fertige Übung zeigt „1:30 min“

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2 und ein Satz Farmer's Walk
- **WHEN** die Satzzeile erscheint
- **THEN** sind Gewicht, Meter und Sekunden lesbar, und nichts läuft über

### Requirement: Stoppuhr für den aktuellen Satz

Der aktuelle Satz mit Sekundenfeld SHALL „Stoppuhr“ anbieten. Sie startet beim Öffnen, zählt hoch und MUST auch nach dem Hintergrund die vergangene Zeit zeigen. Ziel ist die eingetragene, sonst die vorgeschlagene Dauer; beim Erreichen folgen Haptik und „Ziel erreicht“, solange die App im Vordergrund ist, danach zählt sie weiter. Beim Start MUST eine laufende Pause enden. Nur „übernehmen“ trägt die Sekunden ein, danach gelten die Regeln einer getippten Eingabe.

#### Scenario: Zeit übernehmen
- **GIVEN** der aktuelle Satz Unterarmstütz mit Vorschlag 50 s und eine laufende Pause
- **WHEN** der Nutzer die Stoppuhr öffnet, 53 Sekunden hält und „53 s übernehmen“ tippt
- **THEN** endete die Pause beim Öffnen, bei 50 Sekunden kam das Signal, und der Satz ist mit 53 Sekunden erfasst

#### Scenario: Stoppuhr schließen
- **GIVEN** eine laufende Stoppuhr
- **WHEN** der Nutzer das Sheet schließt
- **THEN** bleibt der Satz unverändert

### Requirement: Vorwerte nur aus derselben Messart

Vorwerte MUST nur aus Blöcken stammen, die wie der aktuelle Block messen: in Wiederholungen, auf Zeit (mit und ohne Gewicht) oder als Tragen. Blöcke anderer Messart SHALL die Suche überspringen. Dauer und Strecke eines Vorwerts füllen einen Satz nur, wenn er noch keines von beiden hat; beim Tragen bleibt ein Feld ohne Vorwert leer. Für „auf Zeit“ entfällt das Gewicht des Vorwerts.

#### Scenario: Unterarmstütz nach dem Wechsel
- **GIVEN** das letzte Training hatte Unterarmstütz mit 60 Wiederholungen, das davor einen Satz mit 45 Sekunden
- **WHEN** der Nutzer ein neues Training mit Unterarmstütz auf Zeit startet
- **THEN** ist der Vorwert 45 Sekunden

#### Scenario: Dauer statt Strecke gemessen
- **GIVEN** Farmer's Walk mit dem Vorwert 32 kg und 40 m
- **WHEN** der Nutzer 45 Sekunden einträgt und den Haken antippt
- **THEN** ist der Satz mit 32 kg und 45 Sekunden erfasst, ohne Strecke

### Requirement: Übungstyp beim Wiederholen

„Training wiederholen“ SHALL je Übung den aktuellen Typ aus dem Katalog nehmen. Fehlt die Übung dort, MUST der Typ des wiederholten Trainings gelten. Das wiederholte Training bleibt unverändert.

#### Scenario: Altes Training wiederholen
- **GIVEN** ein altes Training mit Unterarmstütz in Wiederholungen
- **WHEN** der Nutzer es wiederholt
- **THEN** verlangt das neue Training für den Unterarmstütz Sekunden

### Requirement: Zeit und Strecke auf der Uhr

„Satz bereit“ SHALL bei Übungen auf Zeit „Sek.“ und beim Tragen das Gewicht mit genau einem Maß zeigen: Meter, oder Sekunden, wenn der Startwert nur eine Dauer hat. Hat er beides, bleibt die Dauer beim Erledigen erhalten; auch „zuletzt“ und das Ziel nennen dann nur die Meter. Die Digital Crown MUST Sekunden und Meter in Fünferschritten innerhalb der Grenzen des iPhones einstellen. „Satz erledigt“ folgt der Erfassungsregel des Übungstyps und der Regel „Letzte Änderung gilt“.

#### Scenario: Farmer's Walk auf der Uhr
- **GIVEN** der nächste Satz ist Farmer's Walk mit den Startwerten 32 kg und 40 m
- **WHEN** der Nutzer die Meter um eine Raste erhöht und „Satz erledigt“ tippt
- **THEN** ist der Satz am iPhone mit 32 kg und 45 m erfasst

### Requirement: Satz auf dem Sperrbildschirm abhaken

„Satz erledigt“ in der Live-Aktivität MUST den gezeigten nächsten offenen Satz mit den gezeigten Werten erfassen wie „Satz von der Uhr abhaken“, ohne die App zu öffnen und ohne Entsperren zu verlangen. „Timer automatisch starten“ gilt auch hier, auch wenn die vorige Pause bei angehaltener App ablief. Ein Befehl für einen erfassten oder anderen Satz, ein anderes Training oder ein weiterer Tipp binnen 1 s nach dem Erfassen MUST nichts ändern.

#### Scenario: Gezeigten Satz abhaken
- **GIVEN** das iPhone ist gesperrt und die Karte zeigt Bankdrücken Satz 2 von 4 mit 80 kg und 8 Wdh.
- **WHEN** der Nutzer den Haken tippt
- **THEN** ist Satz 2 mit 80 kg × 8 und Satzzeit gespeichert, RIR und Notiz sind unverändert, und die Karte zeigt Satz 3

#### Scenario: Doppelter Tipp
- **GIVEN** die Karte zeigt Satz 2
- **WHEN** der Nutzer den Haken zweimal schnell hintereinander tippt
- **THEN** ist nur Satz 2 erfasst

#### Scenario: Veralteter Stand
- **GIVEN** der Nutzer hat Satz 2 an der Uhr erfasst, die Karte zeigt ihn noch ohne Anpassung
- **WHEN** er dort den Haken tippt
- **THEN** ändert sich kein Satz

#### Scenario: Abmelden
- **GIVEN** Konto A hat ein aktives Training mit Live-Aktivität
- **WHEN** Konto A abgemeldet wird und danach ein Befehl der Karte eintrifft
- **THEN** ändert er weder Daten von A noch von einem anderen Konto

#### Scenario: Offline
- **GIVEN** ein gesperrtes iPhone ohne Netz
- **WHEN** der Nutzer den Haken tippt
- **THEN** ist der Satz auf dem Gerät gespeichert und wird nach dem nächsten Öffnen mit Netz genau einmal synchronisiert

#### Scenario: Parallele Cardio-Einheit
- **GIVEN** ein aktives Training und eine laufende Cardio-Einheit mit eigener Live-Aktivität
- **WHEN** der Nutzer den Haken der Trainingskarte tippt
- **THEN** ist der gezeigte Satz erfasst, und die Cardio-Einheit läuft unverändert weiter

### Requirement: Start nach dem Entsperren fortsetzen
Startet iOS die App bei gesperrtem iPhone, MUST sie nach dem Entsperren die Sitzung lesen, auch wenn die Systemmeldung über den entsperrten Schlüsselbund ausbleibt; spätestens die Rückkehr in den Vordergrund MUST den Start fortsetzen.

#### Scenario: Systemmeldung bleibt aus
- **GIVEN** iOS hat die App bei gesperrtem iPhone gestartet
- **WHEN** der Nutzer entsperrt, die Systemmeldung ausbleibt und die App in den Vordergrund kommt
- **THEN** liest die App die Sitzung und setzt den Start genau einmal fort

### Requirement: Werte auf dem Sperrbildschirm anpassen

„−“ und „+“ der Live-Aktivität MUST das Gewicht um 2,5 kg bzw. 5 lbs, Wiederholungen um 1 und Sekunden oder Meter um 5 ändern, innerhalb der Grenzen des iPhones. Startwerte und Maß folgen der Uhr, nie einem Vorschlag. Angepasste Werte speichert erst „Satz erledigt“; zwischen App, Uhr und Live-Aktivität gilt je Satz die jüngere Änderung.

#### Scenario: Gewicht und Wiederholungen
- **GIVEN** die Karte zeigt 80 kg und 8 Wdh.
- **WHEN** der Nutzer „+“ beim Gewicht, „−“ bei Wdh. und den Haken tippt
- **THEN** ist der Satz mit 82,5 kg × 7 gespeichert

#### Scenario: Anpassen ohne Abhaken
- **GIVEN** die Karte zeigt 80 kg
- **WHEN** der Nutzer „+“ tippt und die App öffnet
- **THEN** ist der Satz in der App unverändert offen

#### Scenario: Spätere Änderung in der App
- **GIVEN** der Nutzer hat auf der Karte „+“ getippt
- **WHEN** er danach in der App für diesen Satz 90 kg einträgt
- **THEN** zeigt die Karte 90 kg

#### Scenario: Vorschlag aktiv
- **GIVEN** „Vorschläge als Vorwerte“ zeigt in der App 82,5 kg, die letzte Einheit war 80 kg
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Karte 80 kg

#### Scenario: Halteübung und Tragen
- **GIVEN** der nächste Satz ist Farmer’s Walk mit 32 kg und 40 m
- **WHEN** der Nutzer bei den Metern „+“ und den Haken tippt
- **THEN** ist der Satz mit 32 kg und 45 m gespeichert; bei einer Halteübung zeigt die Karte Sekunden in Fünferschritten

#### Scenario: Untergrenze
- **GIVEN** die Karte zeigt 1 Wdh.
- **WHEN** der Nutzer „−“ tippt
- **THEN** bleibt der Wert 1

### Requirement: Unbestätigter Satz auf dem Sperrbildschirm

Bestätigt die App das Erfassen nicht binnen 8 s oder scheitert das Speichern, MUST die Live-Aktivität statt der Bedienzeile „Nicht bestätigt. Gainer öffnen“ zeigen und den Satz nicht als erledigt. Ein bis dahin nicht angenommener Befehl MUST verfallen. Beim nächsten Öffnen der App MUST sie den gespeicherten Stand zeigen.

#### Scenario: App vom System beendet
- **GIVEN** iOS hat die App beendet und das iPhone ist gesperrt
- **WHEN** der Nutzer den Haken tippt und iOS die App im Hintergrund startet
- **THEN** steht spätestens nach 8 s „Nicht bestätigt. Gainer öffnen“, und der Satz bleibt auch nach dem Öffnen offen

#### Scenario: Start bei gesperrtem iPhone
- **GIVEN** iOS hat die App bei gesperrtem iPhone für „Satz erledigt“ gestartet
- **WHEN** der Nutzer entsperrt und die App öffnet
- **THEN** ist er weiter angemeldet und sieht sein laufendes Training

#### Scenario: Speichern scheitert
- **GIVEN** der lokale Speicher lehnt die Änderung ab
- **WHEN** der Nutzer den Haken tippt
- **THEN** zeigt die Karte „Nicht bestätigt. Gainer öffnen“

#### Scenario: Rückkehr in die App
- **GIVEN** die Karte zeigt „Nicht bestätigt. Gainer öffnen“
- **WHEN** der Nutzer die App öffnet
- **THEN** zeigt die Karte den nächsten offenen Satz des gespeicherten Trainings mit Bedienzeile
