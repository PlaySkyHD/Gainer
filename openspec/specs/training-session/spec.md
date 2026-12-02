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

Beim Beenden MUST das System prüfen, ob Sätze fehlende Pflichtwerte haben. Gibt es solche Sätze, SHALL ein Dialog mit dem Titel „n Sätze ohne Werte“ (bzw. „1 Satz ohne Werte“) erscheinen und darunter ohne erklärenden Absatz je Übung die offenen Sätze nennen (höchstens vier Übungen, danach „und k weitere“). Er bietet „Vorwerte übernehmen“ als Standardaktion, „Ohne Werte beenden“ als destruktive Aktion und „Weitertrainieren“ zum Abbrechen an. Ohne fehlende Werte wird direkt beendet.

#### Scenario: Vorwerte übernehmen
- **GIVEN** ein Satz ohne Wiederholungen und mit vorhandenem Vorwert 100 kg × 8
- **WHEN** der Nutzer beendet und „Vorwerte übernehmen“ wählt
- **THEN** werden nur die leeren Felder mit 100 kg beziehungsweise 8 gefüllt, bereits eingetragene Werte bleiben unverändert und die Endzeit wird gesetzt

#### Scenario: Vorwert fehlt bei Übernahme
- **GIVEN** ein leerer Satz ohne passenden Vorwert
- **WHEN** der Nutzer „Vorwerte übernehmen“ wählt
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
- **THEN** zeigt der Dialog „4 Sätze ohne Werte“, darunter „Kniebeuge: Satz 3“ und „Rudern: alle 3 Sätze“ und die Aktionen „Vorwerte übernehmen“ (Standard), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ (Abbrechen)

#### Scenario: Fehlwerte-Dialog bei großer Schrift
- **GIVEN** Textgröße 2 und Sätze mit fehlenden Werten
- **WHEN** der Fehlwerte-Dialog erscheint
- **THEN** sind Titel, Liste und Aktionen vollständig lesbar, und keine Knopfbeschriftung bricht mitten im Wort um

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

Gewicht und Wiederholungen SHALL direkt in der Satzzeile über eine numerische Tastatur erfasst werden; Komma und Punkt gelten als Dezimaltrennzeichen. Jede gültige Eingabe MUST sofort lokal gespeichert werden. Ein separater Abschluss-Klick je Satz existiert nicht.

#### Scenario: Satz eintragen
- **GIVEN** ein leerer normaler Satz einer Kraftübung
- **WHEN** der Nutzer „102,5“ ins Gewichtsfeld und „8“ ins Wiederholungsfeld tippt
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

Ein Satz MUST als erfasst gelten, wenn alle Pflichtfelder seines Übungstyps gesetzt sind: Kraft und assistiert benötigen Gewicht und Wiederholungen, Körpergewicht mit Zusatzlast nur Wiederholungen, reines Körpergewicht nur Wiederholungen. Eine Übung gilt als vollständig, wenn alle ihre Sätze erfasst sind.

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

Der Nutzer SHALL Blöcke in einer eigenen Ansicht per Ziehgriff umordnen und dort entfernen können. Über das Blockmenü kann eine Übung durch eine andere ersetzt werden; erfasste Satzwerte bleiben dabei erhalten. Die Auswahl beim Ersetzen folgt „Alternativen beim Ersetzen“. Nach dem Tausch bestätigt die App „Ersetzt durch …“.

#### Scenario: Reihenfolge ändern
- **GIVEN** die Blöcke Bankdrücken, Rudern, Kniebeuge
- **WHEN** der Nutzer Kniebeuge an die erste Position zieht und bestätigt
- **THEN** lautet die gespeicherte Reihenfolge Kniebeuge, Bankdrücken, Rudern

#### Scenario: Übung ersetzen
- **GIVEN** ein Block „Langhantel-Bankdrücken“ mit zwei erfassten Sätzen
- **WHEN** der Nutzer die Übung durch „Kurzhantel-Bankdrücken“ ersetzt
- **THEN** zeigt der Block die neue Übung mit denselben zwei Satzwerten und die Vorwerte beziehen sich auf die neue Übung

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

Leere Satzfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle als Platzhalter zeigen: in Geist Mono Regular und Platzhalterfarbe, eingetragene Werte in Geist Mono halbfett und Primärfarbe, sodass der Unterschied nicht nur an der Farbe hängt. Platzhalter MUST NOT gespeichert werden, solange der Nutzer sie nicht einträgt oder beim Beenden übernimmt.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigen die Sätze als Platzhalter 100 × 8 und 100 × 7, ihre gespeicherten Werte bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** ein Satz zeigt den Platzhalter 100 × 8
- **WHEN** der Nutzer auf das Statusfeld rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer und das Statusfeld ist nicht tippbar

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

Ein aktives Training SHALL oben links die Werkzeugtaste Minimieren (⌄), daneben die Laufzeit und rechts Timer, Menü und die tonale Kopftaste „Beenden“ zeigen, alle auf dem 16-pt-Rand. Die Signalfläche MUST der Aktion des Moments gehören („Pause starten“ bzw. Pausenleiste), nicht dem Ausgang. Der Trainingstitel steht groß am Anfang des Inhalts; ein Tipp darauf ändert ihn. Ein historisches Training zeigt links die Werkzeugtaste Schließen (X), mittig Titel und Datum und rechts das Menü.

#### Scenario: Historisches Training öffnen
- **GIVEN** ein abgeschlossenes Training vom 15. Oktober
- **WHEN** der Nutzer es im Tagebuch öffnet
- **THEN** zeigt der Kopf die Werkzeugtaste Schließen, den Titel mit „Do. 15.10.“ und das Menü, aber keine Taste „Beenden“

#### Scenario: Kopf eines gerade gestarteten Trainings
- **GIVEN** ein aktives Training wurde gerade gestartet
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf „0:00“ und „Beenden“ als tonale Taste ohne Signalfläche

### Requirement: Metadatenkarte

Unter dem Trainingstitel SHALL statt einer Karte eine Reihe Meta-Chips stehen: „Start 18:53“ mit Uhr, bei beendeten Trainings „Ende 19:40“, und „Notiz“ mit Sprechblase; sie öffnen die vorhandenen Editoren. Antippen einer Zeit öffnet ein Sheet mit den Zeilen „Datum“ und „Uhrzeit“, deren Kalender bzw. Uhrzeit unter der Zeile aufklappt; „Fertig“ übernimmt.

#### Scenario: Startzeit ändern
- **GIVEN** die Meta-Chips eines Trainings mit „Start 18:53“
- **WHEN** der Nutzer „Start 18:53“ antippt, unter „Uhrzeit“ eine neue Zeit wählt und „Fertig“ tippt
- **THEN** zeigt der Chip den neuen Wert und die Trainingsdauer im Tagebuch passt sich an

### Requirement: Übungskarte

Jeder Übungsblock SHALL eine Karte sein mit Übungsname (fett), darunter der Übungsnotiz in kleinem Sekundärtext, rechts einem „…“-Menü, einer Spaltenüberschrift, den Satzzeilen und einer Fußzeile mit „+ Satz hinzufügen“. Verlauf, Graph und Rekorde stehen im „…“-Menü der Übung. Supersets werden als zusammenhängende Karte mit Buchstabenkennung A/B dargestellt.

#### Scenario: Fußzeilenaktionen
- **GIVEN** eine Übungskarte „Beinbeuger“
- **WHEN** der Nutzer ihr „…“-Menü öffnet und „Rekorde“ wählt
- **THEN** öffnen sich die persönlichen Rekorde von „Beinbeuger“ in einem Sheet

### Requirement: Satzzeile

Über den Sätzen einer Übung SHALL einmal die Spaltenköpfe „Satz“, „Kg“, „Wdh.“ (und „RIR“, falls eingeschaltet) als Kennungen stehen. Eine Satzzeile SHALL links die Satznummer im Quadrat (26 pt, Radius 6; Nummer, W oder D), dann die Eingabefelder und rechts das Statusfeld (Quadrat 40 pt) zeigen. Ein Tipp auf die Satznummer öffnet das Satzmenü (Satzart, Notiz, Duplizieren, Verschieben, Entfernen). Eine Satznotiz steht nur, wenn es eine gibt, darunter. Spalten richten sich nach dem Übungstyp.

#### Scenario: Zeile mit Vorwert und Eintrag
- **GIVEN** Satz 1 ist mit 20 kg × 6 eingetragen, Satz 2 zeigt den Vorwert 15 × 7
- **WHEN** die Übungskarte angezeigt wird
- **THEN** erscheinen 20 und 6 halbfett in Primärtext, 15 und 7 normal in Platzhalterfarbe, und die Kennungen Kg und Wdh. stehen nur einmal über den Sätzen

#### Scenario: Reines Körpergewicht
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** ihre Satzzeile angezeigt wird
- **THEN** fehlt die Spalte „Kg“ und „Wdh.“ rückt nach links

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

Der Fehlwerte-Dialog SHALL wie in „Training beenden mit Fehlwerte-Dialog“ aufgebaut sein: Titel mit der Zahl der Sätze ohne Werte, Liste je Übung, keine Erklärung, Aktionen „Vorwerte übernehmen“, „Ohne Werte beenden“ und „Weitertrainieren“. Die Zusammenfassung zeigt Illustration, motivierenden Titel, „Dein n. Training · m. diese Woche“, Volumen, Sätze und Wiederholungen als Kennung mit Anzeige, den besten Satz je Übung und „Noch nicht fertig? Training fortsetzen“.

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
- **THEN** heißt der Dialog „1 Satz ohne Werte“, und unter dem Titel steht nur die Liste ohne erklärenden Absatz

### Requirement: Plan- und Wiederholen-Ansichten

Der Planeditor SHALL einen großen Titel, die tonale Taste „Training beginnen“, ein Panel mit Name und Notizen, die Wahl „Gewichte übernehmen“ („Aus letztem Training der Übung“ oder „Aus letztem Training mit diesem Plan“), je Eintrag ein Panel mit Satzanzahl und „Übung hinzufügen“ zeigen. „Training wiederholen“ ist ein Sheet mit „Training beginnen“ und den Vorwertquellen „Aktuellste“, „Wiederholtes Training“ und, nur bei Trainings aus einem Plan, „Trainingsplan“; die gewählte trägt einen Haken.

#### Scenario: Vorwertquelle beim Wiederholen
- **GIVEN** das Sheet „Training wiederholen“ für ein Training vom 9. Oktober
- **WHEN** der Nutzer „Wiederholtes Training“ wählt und „Training beginnen“ tippt
- **THEN** startet ein neues Training, dessen Platzhalter die Werte vom 9. Oktober zeigen

### Requirement: Satzlabel übernimmt Vorwerte

Das Statusfeld rechts in der Satzzeile SHALL eine Trefferfläche von 52 × 52 pt haben und nur dann tippbar sein, wenn ein Vorwert mindestens ein leeres Feld des Satzes füllen würde; sonst ist er für VoiceOver nur Anzeige. Die Übernahme SHALL mit leichter Haptik und Ansage bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver das Statusfeld erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe vollständig, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen, die Werte ohne Feldfläche zeigen und das Statusfeld als gefülltes Signalquadrat mit Tintenhaken zeigen. Ein erfasster Satz, der genau die Vorwerte ohne RIR und Notiz enthält, SHALL sich per Tipp auf den Haken wieder öffnen; innerhalb von 500 ms nach dem Erfassen nicht, damit ein Doppeltipp ihn nicht sofort zurücknimmt.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an und zeigt den Haken von Satz 1 als gefülltes Signalquadrat

#### Scenario: Versehentlich übernommenen Satz wieder öffnen
- **GIVEN** Satz 2 wurde per Statusfeld mit den Vorwerten 80 kg × 8 erfasst
- **WHEN** der Nutzer eine Sekunde später den Haken erneut tippt
- **THEN** ist Satz 2 wieder offen und zeigt 80 kg × 8 als Vorwert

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
