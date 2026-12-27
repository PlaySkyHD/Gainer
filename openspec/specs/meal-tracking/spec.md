# meal-tracking Specification

## Purpose
Offline-first Ernährungstagebuch mit vier Mahlzeiten und Nährwert-Snapshots je Eintrag, Stückzahlen, Salz und Ballaststoffen, Tages- und Durchschnittswerten und dem gemeinsamen Hinzufügen-Sheet.

## Requirements

### Requirement: Ernährungstag mit vier Mahlzeiten

Das System MUST pro Nutzer und lokalem Kalendertag die festen Mahlzeiten `Breakfast`, `Lunch`, `Dinner` und `Snacks` bereitstellen. Ein Ernährungseintrag MUST genau einer Mahlzeit zugeordnet sein und SHALL innerhalb seiner Mahlzeit eine stabile Position besitzen.

#### Scenario: Leeren Ernährungstag öffnen

- **GIVEN** ein authentifizierter Nutzer besitzt am gewählten lokalen Kalendertag noch keine Ernährungseinträge
- **WHEN** er das Ernährungstagebuch öffnet
- **THEN** zeigt die Anwendung die vier leeren Mahlzeiten und Tageswerte von null, ohne Datensätze anderer Nutzer anzuzeigen

#### Scenario: Eintrag einer Mahlzeit zuordnen

- **GIVEN** ein Nutzer wählt ein Lebensmittel und die Mahlzeit `Breakfast`
- **WHEN** er den Eintrag speichert
- **THEN** erscheint der Eintrag ausschließlich an diesem Tag unter Frühstück und fließt genau einmal in dessen Mahlzeiten- und Tagessumme ein

### Requirement: Nährwert-Snapshot pro Eintrag

Jeder Ernährungseintrag MUST eine stabile ID, Produktname, Menge, Mengeneinheit, Kilokalorien sowie optional Protein, Kohlenhydrate und Fett als Snapshot speichern. Ein externer Eintrag SHALL zusätzlich Anbieter, Barcode, Bezugsbasis der Nährwerte und Abrufzeitpunkt speichern. Spätere Änderungen der externen Quelle MUST bestehende Ernährungseinträge unverändert lassen.

#### Scenario: Open-Food-Facts-Produkt übernehmen

- **GIVEN** ein Produkt liefert gültige Nährwerte pro 100 Gramm
- **WHEN** der Nutzer 150 Gramm davon in eine Mahlzeit übernimmt
- **THEN** speichert das System Produkt- und Quellen-Snapshot sowie die für 150 Gramm deterministisch berechneten Nährwerte

#### Scenario: Externer Produktdatensatz ändert sich später

- **GIVEN** ein Ernährungseintrag enthält einen gespeicherten Produkt-Snapshot
- **WHEN** Open Food Facts Name oder Nährwerte desselben Barcodes später ändert
- **THEN** bleibt der historische Ernährungseintrag unverändert und eine erneute Auswahl verwendet einen neuen Snapshot

### Requirement: Menge und Nährwerte deterministisch berechnen

Das System MUST bei grammbezogenen Produktdaten die Eintragswerte proportional aus Menge und Nährwerten pro 100 Gramm berechnen und mit einer dokumentierten Rundungsregel speichern. Die Menge MUST positiv und endlich sein, Kilokalorien MUST endlich und nicht negativ sein, denn 0 kcal sind erlaubt (etwa bei „Selbst gesalzen“). Optionale Makros MUST nicht negativ und endlich sein. Produkte mit fehlender verwertbarer Energieangabe DÜRFEN nicht ohne manuelle Ergänzung übernommen werden.

#### Scenario: Grammmenge ändern

- **GIVEN** ein Eintrag enthält 250 kcal und 20 g Protein pro 100 g
- **WHEN** der Nutzer die Menge auf 150 g setzt
- **THEN** berechnet das System 375 kcal und 30 g Protein nach der festgelegten Rundungsregel

#### Scenario: Produkt ohne Energieangabe

- **GIVEN** ein externer Treffer enthält keine verwertbare Kilokalorienangabe
- **WHEN** der Nutzer ihn übernehmen möchte
- **THEN** fordert die Anwendung eine gültige manuelle Energieangabe oder verweigert das Speichern und erfindet keinen Wert

### Requirement: Einträge bearbeiten, verschieben und löschen

Ein Nutzer SHALL eigene Ernährungseinträge bearbeiten, zwischen Mahlzeiten verschieben, neu anordnen und löschen können. Jede Änderung MUST die aktuelle Basisversion prüfen; eine Löschung MUST über den Sync als Tombstone übertragen werden.

#### Scenario: Eintrag zu Snacks verschieben

- **GIVEN** ein eigener Eintrag befindet sich unter Mittagessen
- **WHEN** der Nutzer ihn zu Snacks verschiebt
- **THEN** ändern sich Mahlzeitenzuordnung und Summen atomar, ohne einen zweiten Eintrag zu erzeugen

#### Scenario: Veraltete Bearbeitung

- **GIVEN** ein Eintrag wurde seit dem lokalen Laden auf dem aktiven Gerät verändert
- **WHEN** eine Änderung mit veralteter Basisversion synchronisiert wird
- **THEN** lehnt der Server sie als sichtbaren Konflikt ab und überschreibt keinen Stand still

#### Scenario: Ersten Eintrag löschen

- **GIVEN** unter Frühstück liegen drei Einträge auf den Positionen 0, 1 und 2
- **WHEN** der Nutzer den ersten löscht und die übrigen auf 0 und 1 nachrücken
- **THEN** übernimmt der Server den Stand mit denselben Eintrags-IDs und meldet keinen Konflikt

#### Scenario: Einträge umsortieren

- **GIVEN** zwei Einträge einer Mahlzeit tauschen ihre Positionen oder ein neuer Eintrag kommt an Position 0
- **WHEN** der Tag synchronisiert wird
- **THEN** speichert der Server die neue Reihenfolge atomar und meldet keinen Konflikt

### Requirement: Manuelle und wiederverwendbare Lebensmittel

Die Anwendung MUST einen manuellen Eintrag mit frei benanntem Lebensmittel und validierten Nährwerten ermöglichen. Sie SHALL zuletzt beziehungsweise häufig verwendete eigene Snapshots und gespeicherte Lebensmittel lokal anbieten, ohne dafür eine externe Suche auszulösen oder Daten anderer Nutzer einzubeziehen.

#### Scenario: Produkt fehlt extern

- **GIVEN** Barcode-Lookup und Produktsuche liefern keinen geeigneten Treffer
- **WHEN** der Nutzer Name, Menge und Kilokalorien manuell eingibt
- **THEN** kann er den Eintrag ohne Open-Food-Facts-Abhängigkeit speichern und später wiederverwenden

#### Scenario: Zuletzt verwendetes Lebensmittel offline wählen

- **GIVEN** ein eigener früherer Snapshot ist lokal vorhanden und das Gerät ist offline
- **WHEN** der Nutzer ihn erneut auswählt und die Menge ändert
- **THEN** wird ein neuer lokaler Ernährungseintrag mit eigenem Snapshot und Outbox-Mutation angelegt

#### Scenario: Gespeichertes Lebensmittel offline per Barcode finden

- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 gespeichert, und das Gerät ist offline
- **WHEN** die App-Datenschicht diesen Barcode nachschlägt
- **THEN** liefert sie „Skyr“ aus dem lokalen Bestand ohne externen Aufruf, ein archiviertes Lebensmittel nicht

### Requirement: Mahlzeiten- und Tagessummen

Das System MUST Kilokalorien und vorhandene Makros pro Mahlzeit und Tag deterministisch aus den eigenen Ernährungseinträgen summieren. Für Analytics SHALL an einem Tag mit mindestens einem Ernährungseintrag die Tagebuchsumme gelten; andernfalls darf der vorhandene manuelle Check-in-Tageswert als Legacy-Fallback dienen. Beide Quellen DÜRFEN niemals addiert und als eine Tagesaufnahme ausgegeben werden.

#### Scenario: Tagebuchsumme statt manuellem Legacy-Wert

- **GIVEN** ein Tag besitzt Ernährungseinträge und zusätzlich einen älteren manuellen Kalorienwert im Check-in
- **WHEN** Dashboard oder MCP-Server die Tagesernährung abfragt
- **THEN** verwendet das System nachvollziehbar die Tagebuchsumme und addiert den manuellen Wert nicht hinzu

#### Scenario: Tag ohne Mahlzeiteneinträge

- **GIVEN** ein Tag besitzt keine Ernährungseinträge, aber einen manuellen Check-in-Wert
- **WHEN** die Ernährungskennzahl berechnet wird
- **THEN** bleibt der manuelle Wert als Legacy-Fallback verfügbar und wird als solche Quelle gekennzeichnet

### Requirement: Offline-Erfassung und idempotenter Sync

Die App MUST lokal verfügbare Ernährungstage und eigene Lebensmittel-Snapshots offline anzeigen. Anlegen, Bearbeiten, Verschieben und Löschen MUST jeweils atomar mit stabiler Mutation-ID in der kontogetrennten lokalen Datenbank und Outbox gespeichert und idempotent synchronisiert werden. Die lokale BLS-Suche MUST offline funktionieren; Produktsuche und Barcode-Lookup bei Open Food Facts MUST offline eindeutig als nicht verfügbar gelten.

#### Scenario: Frühstück offline erfassen
- **GIVEN** das Gerät ist offline und ein zuletzt verwendetes Lebensmittel ist lokal verfügbar
- **WHEN** der Nutzer es zum Frühstück hinzufügt
- **THEN** erscheinen Eintrag und neue Summen sofort lokal und bleiben nach einem Neustart der App bis zum späteren Sync erhalten

#### Scenario: Sitzung läuft vor Upload ab
- **GIVEN** Ernährungsmutationen warten in der Outbox und die Sitzung läuft ab
- **WHEN** die App synchronisieren möchte
- **THEN** bleiben sie dem ursprünglichen Konto zugeordnet, werden nicht gesendet und erst nach dessen erneuter Anmeldung fortgesetzt

#### Scenario: Verlorene Bestätigung
- **GIVEN** der Server hat eine Ernährungsmutation gespeichert, aber die Bestätigung geht verloren
- **WHEN** derselbe Request mit derselben Mutation-ID erneut eintrifft
- **THEN** bestätigt der Server denselben Stand und erzeugt weder doppelten Eintrag noch doppelte Tagessumme

### Requirement: Nutzerisolation

Listen, Details, Mutationen, Summen, zuletzt verwendete Lebensmittel, Sync-Changes, Analytics und AI-Fakten MUST ausschließlich an den authentifizierten Nutzer gebunden sein. Eine übermittelte UserId DARF die serverseitige Zuordnung nicht bestimmen.

#### Scenario: Fremden Ernährungstag adressieren

- **GIVEN** Nutzer A kennt eine Eintrags-ID von Nutzer B
- **WHEN** Nutzer A sie liest, ändert oder löscht
- **THEN** behandelt das Backend sie wie eine nicht vorhandene Ressource und verändert keine Daten von Nutzer B

### Requirement: Menge in Stück

Der Nutzer SHALL die Menge eines Lebensmittels mit bekanntem Stückgewicht als Anzahl eingeben können. Der Mengenschritt SHALL „Gramm | Stück“ anbieten, wenn ein Stückgewicht bekannt ist. Ein zuletzt verwendetes Lebensmittel beginnt mit der zuletzt eingetragenen Menge (in Stück nur, wenn sie zuletzt in Stück erfasst war); sonst beginnt der Schritt mit 1 Stück bzw. 100 g. Die App SHALL die Grammzahl als Anzahl × Stückgewicht berechnen und den Eintrag in der Liste mit der Anzahl anzeigen.

#### Scenario: Vier Eier
- **GIVEN** „Ei, gekocht“ mit 50 g pro Stück in „Zuletzt verwendet“
- **WHEN** der Nutzer das Ei antippt, „Stück“ auf 4 stellt und „Hinzufügen“ tippt
- **THEN** entsteht ein Eintrag mit 200 g, und die Liste zeigt ihn mit 4 Stück und 310 kcal

#### Scenario: Manuell mit Stückgewicht
- **GIVEN** das manuelle Formular
- **WHEN** der Nutzer „In Stück angeben“ einschaltet, „Gewicht pro Stück“ 50 g eingibt und die Anzahl auf 4 stellt
- **THEN** zeigt „Menge“ die Ergebniszeile „= 200 g“ ohne Eingabefeld, und beim nächsten Mal kennt „Zuletzt verwendet“ das Stückgewicht

#### Scenario: Kein Stückgewicht bekannt
- **GIVEN** ein Lebensmittel ohne Stückgewicht
- **WHEN** der Nutzer es antippt
- **THEN** zeigt der Mengenschritt nur Gramm, und eine Anzahl lässt sich nicht wählen

### Requirement: Stückzahl passt zur Menge

Server und App MUST einen Eintrag ablehnen, dessen Grammzahl nicht Stückzahl × Stückgewicht entspricht, und eine Stückzahl ohne Stückgewicht. Bei der KI-Schätzung SHALL eine unpassende Stückangabe verworfen werden, die Schätzung in Gramm bleibt erhalten.

#### Scenario: KI zählt Eier
- **GIVEN** die Beschreibung „4 Eier“
- **WHEN** die KI 4 Stück zu je 55 g und 220 g liefert
- **THEN** zeigt der Vorschlag „4 Stk · 220 g · …“

### Requirement: Salz je Eintrag und Tag

Einträge und Gerichtsbestandteile SHALL optional Salz in Gramm pro 100 g speichern. Das System SHALL Salz mit der Menge skalieren und zur Tagessumme addieren. Einträge ohne Salzangabe MUST NOT als 0 g zählen, sondern bleiben leer.

#### Scenario: Brot mit Salzangabe
- **GIVEN** ein Brot mit 1,25 g Salz pro 100 g
- **WHEN** der Nutzer 50 g einträgt
- **THEN** zählt der Eintrag 0,63 g Salz zur Tagessumme

#### Scenario: Eintrag ohne Salz
- **GIVEN** ein Apfel ohne Salzangabe und ein Brot mit 0,63 g Salz
- **WHEN** die Tagessumme berechnet wird
- **THEN** beträgt sie 0,63 g Salz

### Requirement: Selbst gesalzen

Der Nutzer SHALL Salz, das er selbst ans Essen gibt, als eigenen Eintrag einer Mahlzeit oder als Bestandteil eines Gerichts hinzufügen können: per Schnellwahl (Prise 0,5 g, halber Teelöffel 3 g, Teelöffel 6 g) oder mit eigener Menge. Dieser Eintrag MUST 0 kcal haben und nur zum Salz des Tages zählen. Einträge mit 0 kcal SHALL dafür allgemein gültig sein.

#### Scenario: Hähnchen mit Reis und Gemüse, selbst gewürzt
- **GIVEN** das Mittagessen enthält Hähnchen, Reis und Gemüse
- **WHEN** der Nutzer unter „Hinzufügen“ für Mittag „Salz hinzufügen“ wählt und „Teelöffel“ übernimmt
- **THEN** enthält das Mittagessen einen Eintrag „Salz 6 g · 0 kcal“, und das Salz des Tages steigt um 6 g

### Requirement: Ballaststoffe je Eintrag und Tag

Einträge, Tagesvorlagen-Einträge und Gerichtsbestandteile SHALL optional Ballaststoffe in Gramm pro 100 g speichern. Das System SHALL Ballaststoffe mit der Menge skalieren und zur Tagessumme addieren. Einträge ohne Angabe MUST NOT als 0 g zählen, sondern bleiben leer. Werte unter 0 g oder über 100 g pro 100 g MUST abgelehnt werden.

#### Scenario: Haferflocken mit Angabe
- **GIVEN** Haferflocken mit 10 g Ballaststoffen pro 100 g
- **WHEN** der Nutzer 80 g einträgt
- **THEN** zählt der Eintrag 8 g Ballaststoffe zur Tagessumme

#### Scenario: Eintrag ohne Angabe
- **GIVEN** ein Eintrag ohne Ballaststoffangabe und Haferflocken mit 8 g Ballaststoffen
- **WHEN** die Tagessumme berechnet wird
- **THEN** beträgt sie 8 g Ballaststoffe

#### Scenario: Ungültiger Wert
- **GIVEN** das manuelle Formular
- **WHEN** der Nutzer 120 g Ballaststoffe pro 100 g eingibt
- **THEN** wird der Eintrag nicht gespeichert und das Feld zeigt einen Fehler

#### Scenario: Gericht übernimmt Ballaststoffe
- **GIVEN** ein Gericht mit einem Bestandteil von 6 g Ballaststoffen pro 100 g und 200 g Standardportion
- **WHEN** der Nutzer das Gericht mit Faktor 1 zu einem Tag hinzufügt
- **THEN** enthält der neue Eintrag 12 g Ballaststoffe

### Requirement: Kompatibilität mit älteren Apps

Der Server SHALL Sync-Payloads ohne Ballaststoff- oder Koffeinfelder annehmen und die Werte leer lassen. Die App SHALL Ballaststoffe und Koffein nur senden, wenn ein Wert gesetzt ist. Fehlt einem Eintrag die Uhrzeit, MUST der Server die gespeicherte Uhrzeit derselben Eintrags-ID am Tag behalten, sonst die Standardzeit der Mahlzeit setzen, ohne Konflikt.

#### Scenario: Alte App sendet Eintrag
- **GIVEN** eine App-Version ohne Ballaststoffe und Koffein
- **WHEN** sie einen Tag mit einem Eintrag synchronisiert
- **THEN** speichert der Server den Eintrag mit leeren Ballaststoffen und leerem Koffein und meldet keinen Konflikt

#### Scenario: Alte App ohne Uhrzeit
- **GIVEN** ein Tag mit einem Kaffee um 07:30 und eine App ohne Uhrzeitfeld
- **WHEN** sie den Tag mit dem Kaffee und einem neuen Snack speichert
- **THEN** behält der Kaffee 07:30, der Snack erhält 15:00 und es gibt keinen Konflikt

### Requirement: Durchschnitt aus lokalen Tagen

Die App SHALL für die letzten 7 und 30 Kalendertage Ø Kalorien, Protein, Kohlenhydrate und Fett je erfasstem Tag aus den lokalen Ernährungstagen berechnen, ohne Netzwerk. Tage ohne Einträge MUST NOT als 0 kcal zählen. Heute MUST nur zählen, wenn es Einträge hat; sonst endet das Fenster gestern.

#### Scenario: Arbeitsbeispiel 7 Tage
- **GIVEN** heute ist der 19.10.2026 mit 1.900 kcal (Protein 130 g, Kohlenhydrate 200 g, Fett 60 g); erfasst sind außerdem 13.10. mit 2.000 kcal (120/250/70), 14.10. mit 2.300 (150/260/80), 15.10. mit 2.530 (160/300/90) und 17.10. mit 2.070 (140/230/70); 16.10. und 18.10. sind leer
- **WHEN** der Nutzer „7 Tage“ wählt
- **THEN** zeigt die App „Ø 2.160 kcal“ (10.800 / 5), „5 von 7 Tagen erfasst“, Protein 140 g (700 / 5), Kohlenhydrate 248 g (1.240 / 5), Fett 74 g (370 / 5)

#### Scenario: Heute ohne Einträge
- **GIVEN** dieselben Daten, aber heute hat keinen Eintrag
- **WHEN** der Nutzer „7 Tage“ wählt
- **THEN** reicht das Fenster vom 12.10. bis 18.10., „4 von 7 Tagen erfasst“, Ø 2.225 kcal (8.900 / 4)

#### Scenario: 30 Tage
- **GIVEN** zusätzlich der 1.10. mit 3.000 kcal
- **WHEN** der Nutzer „30 Tage“ wählt
- **THEN** zählt der 1.10. mit und es sind „6 von 30 Tagen erfasst“

### Requirement: Zielvergleich

Gilt ein Zielplan, SHALL die App das Kalorienziel des jeweiligen Tages einschließlich Aktivitätsausgleich verwenden und die erfassten Tage mit |kcal − Ziel| ≤ 10 % des Ziels als „im Zielbereich“ zählen (Grenze inklusive). Ohne Zielplan MUST der Vergleich ausgeblendet sein.

#### Scenario: Grenzen im Arbeitsbeispiel
- **GIVEN** das Ziel 2.300 kcal und das Arbeitsbeispiel 7 Tage
- **WHEN** die App vergleicht
- **THEN** zeigt sie „Ziel Ø 2.300 kcal“ und „3 von 5 Tagen im Zielbereich ±10 %“ (2.300 exakt, 2.530 = +10 % und 2.070 = −10 % zählen; 2.000 und 1.900 nicht)

#### Scenario: Zielwechsel im Zeitraum
- **GIVEN** Ziel 2.000 kcal bis 15.10. und 2.500 kcal ab 16.10.; erfasst sind 15.10. und 16.10. je mit 2.000 kcal
- **WHEN** die App vergleicht
- **THEN** ist Ø Ziel 2.250 kcal und 1 von 2 Tagen im Zielbereich

#### Scenario: Tag mit Aktivitätsausgleich
- **GIVEN** Ziel 2.000 kcal, Ausgleich an mit +250 kcal am 16.10., erfasst sind 2.450 kcal am 16.10.
- **WHEN** die App vergleicht
- **THEN** gilt 2.250 kcal als Ziel des 16.10., und der Tag liegt im Zielbereich

### Requirement: Einstieg und Ansicht

Der Tab „Essen“ SHALL unter der Tageskarte eine Zeile „Durchschnitt“ mit Kurzwerten zeigen, die das Sheet „Durchschnitt“ mit Umschalter 7 Tage / 30 Tage öffnet. Ohne Einträge MUST die Zeile „Noch keine Einträge“ zeigen und nichts öffnen. Das Diagramm MUST leere Tage ohne Balken darstellen und beschriften.

#### Scenario: Leerer Zustand
- **GIVEN** keine Einträge in den letzten 30 Tagen
- **WHEN** der Nutzer den Tab „Essen“ öffnet
- **THEN** zeigt die Zeile „Noch keine Einträge“ ohne Pfeil

### Requirement: Übernehmen schließt und setzt zurück

Ein Treffer aus Suche, Barcode, „Zuletzt verwendet“ oder „Gespeicherte Lebensmittel“ SHALL den Mengenschritt öffnen; erst dort speichert „Hinzufügen“. Nach erfolgreichem Speichern eines Treffers, eines manuellen Eintrags, von Salz oder über „+“ SHALL das Sheet schließen, außer „Mehrere hinzufügen“ ist an. Schlägt das Speichern fehl, MUST das Sheet offen bleiben und den Fehler zeigen. Jedes Öffnen SHALL auf der Startseite mit leerer Suche, ohne alte Treffer und mit Quelle „Alle“ beginnen.

#### Scenario: Treffer übernehmen
- **GIVEN** die Suche zeigt „Hafer Flocken“
- **WHEN** der Nutzer den Treffer antippt und im Mengenschritt „Hinzufügen“ tippt
- **THEN** ist der Eintrag mit 100 g in der Mahlzeit gespeichert und das Sheet geschlossen

#### Scenario: Nächstes Öffnen
- **GIVEN** der Nutzer hat zuvor „Haferflocken“ gesucht und übernommen
- **WHEN** er das Sheet erneut öffnet und ins Suchfeld tippt
- **THEN** ist das Suchfeld leer und es stehen keine Treffer da

#### Scenario: Zeile aus Zuletzt verwendet antippen
- **GIVEN** die Startseite zeigt „Banane · 120 g · 112 kcal“ unter „Zuletzt verwendet“
- **WHEN** der Nutzer auf die Zeile selbst tippt
- **THEN** öffnet der Mengenschritt mit 120 g, und es ist noch nichts gespeichert

### Requirement: Mahlzeit-Tabs nur auf der Startseite

Die Auswahl der Mahlzeit SHALL nur auf der Startseite „Hinzufügen“ erscheinen und MUST NOT auf den Unterseiten stehen.

#### Scenario: Unterseite Suche
- **GIVEN** das Sheet zeigt die Startseite mit Mahlzeit-Tabs
- **WHEN** der Nutzer „Lebensmittel suchen“ wählt
- **THEN** stehen auf der Unterseite keine Mahlzeit-Tabs

### Requirement: Eine Trefferliste mit Quellenfilter

Die Suche SHALL Treffer aus dem Lebensmittelkatalog (BLS) und Markenprodukte (Open Food Facts) in einer Liste zeigen; jede Zeile zeigt Marke, falls vorhanden, und „kcal je 100 g“. Ein Filter „Alle · Lebensmittel · Marken“ SHALL die Liste auf eine Quelle beschränken. Die Quelle steht im Mengenschritt und beim Bearbeiten eines Eintrags. Vor der ersten Eingabe zeigt die Suche die zuletzt verwendeten Lebensmittel.

#### Scenario: Nur Produkte
- **GIVEN** Treffer aus beiden Quellen
- **WHEN** der Nutzer den Filter „Marken“ wählt
- **THEN** zeigt die Liste nur Produkte von Open Food Facts

### Requirement: Online-Suche sichtbar starten

Solange für die aktuelle Eingabe nicht online gesucht wurde und eine Online-Anbindung besteht, SHALL unter den Treffern „Auch Markenprodukte suchen“ stehen. Der Filter „Marken“ SHALL diese Suche ebenfalls starten. Ohne Online-Anbindung SHALL er „Markensuche braucht Internet.“ zeigen.

#### Scenario: Produkte ergänzen
- **GIVEN** der Nutzer hat „Banane“ eingegeben und sieht Treffer aus dem Lebensmittelkatalog
- **WHEN** er „Auch Markenprodukte suchen“ antippt
- **THEN** stehen die Markenprodukte in derselben Liste

#### Scenario: Neue Eingabe
- **GIVEN** Markenprodukte für „Banane“ werden angezeigt
- **WHEN** der Nutzer „Hafer“ eingibt
- **THEN** verschwinden die Markenprodukte, und „Auch Markenprodukte suchen“ steht wieder unter der Liste

### Requirement: Mehrere hinzufügen

Langes Drücken auf „+“ im Kopf einer Mahlzeit oder auf das Plus der Ernährung SHALL „Mehrere hinzufügen“ anbieten; VoiceOver SHALL die Aktion am „+“ einer Mahlzeit finden. Ein Schalter „Mehrere hinzufügen“ am Ende der Startseite SHALL den Modus schalten. In diesem Modus SHALL das Sheet nach jedem erfolgreichen Eintrag offen bleiben, zur Seite zurückkehren, von der das Lebensmittel kam, die Suche leeren und den Eintrag mit „Rückgängig“ bestätigen. „Fertig“ im Kopf SHALL das Sheet schließen.

#### Scenario: Zwei Lebensmittel zum Mittagessen
- **GIVEN** der Nutzer drückt lange auf „+“ im Kopf des Mittagessens und wählt „Mehrere hinzufügen“
- **WHEN** er nacheinander „Hafer Flocken“ und „Banane roh“ über die Suche übernimmt
- **THEN** enthält das Mittagessen beide Einträge, das Sheet ist noch offen und das Suchfeld leer

#### Scenario: Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ auf der Startseite offen
- **WHEN** der Nutzer „Fertig“ antippt
- **THEN** schließt das Sheet

#### Scenario: Ohne langes Drücken
- **GIVEN** das Hinzufügen-Sheet zeigt die Startseite
- **WHEN** der Nutzer den Schalter „Mehrere hinzufügen“ einschaltet
- **THEN** ist das Sheet im Modus „Mehrere hinzufügen“ mit „Fertig“ im Kopf

### Requirement: Gegliederte Startseite

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld „Lebensmittel oder Marke“ mit Barcode-Knopf, dann gleich breite Schnellaktionen „Barcode“, „KI-Schätzung“, „Etikett scannen“ und „Manuell“. Danach folgt „Zuletzt verwendet“ (Speisen in 600), dann ruhige Zeilen „Gespeicherte Lebensmittel“ mit Anzahl, „Gespeicherte Gerichte“ und „Salz“, zuletzt „Mehrere hinzufügen“. Eine Unterseite SHALL oben beginnen, auch nach Scrollen der Startseite.

#### Scenario: Reihenfolge
- **GIVEN** das Sheet „Hinzufügen“ ist offen und es gibt zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** steht das Suchfeld über den Schnellaktionen, „Zuletzt verwendet“ folgt direkt darauf, „Salz“ steht nach den Zuletzt-Einträgen, und der Schalter „Mehrere hinzufügen“ steht zuletzt

#### Scenario: Ausblenden unter dem Kopf
- **GIVEN** die Startseite ist länger als das Sheet
- **WHEN** der Nutzer nach unten scrollt
- **THEN** blendet der Inhalt, der unter Kopf und Mahlzeit-Auswahl gleitet, am oberen Rand aus

#### Scenario: Inhalte vor Aktionen
- **GIVEN** es gibt mehr als fünf zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** ist „Zuletzt verwendet“ eine Überschrift, die Namen der Lebensmittel stehen in 600 und „Alle anzeigen ›“ in 500 mit Chevron

#### Scenario: Gespeicherte Lebensmittel vor Gerichten
- **GIVEN** der Nutzer hat drei aktive und ein archiviertes gespeichertes Lebensmittel
- **WHEN** er die Startseite des Hinzufügen-Sheets ansieht
- **THEN** steht die Zeile „Gespeicherte Lebensmittel“ mit der Anzahl 3 direkt vor „Gespeicherte Gerichte“

### Requirement: Wassermenge pro Tag

Das System SHALL pro Nutzer und lokalem Kalendertag höchstens eine Wassermenge in ganzen Millilitern speichern, unter einer festen ID je Nutzer und Tag (UUID v8 aus SHA-256). Die Menge MUST zwischen 0 und 10.000 ml liegen. Jede Änderung MUST die neue Tagesmenge setzen, die Basisversion prüfen und die Version erhöhen. Ein anderes Datum für eine bekannte ID und eine zweite ID für einen belegten Tag MUST als ungültig abgelehnt werden. Ein Tag mit 0 ml SHALL bestehen bleiben.

#### Scenario: Erstes Glas des Tages

- **GIVEN** für den 25.10.2026 ist noch keine Wassermenge gespeichert
- **WHEN** der Nutzer 300 ml hinzufügt
- **THEN** speichert das System für diesen Tag 300 ml mit Version 1

#### Scenario: Weitere Menge hinzufügen

- **GIVEN** für den Tag sind 1.250 ml mit Version 3 gespeichert
- **WHEN** der Nutzer weitere 500 ml hinzufügt
- **THEN** sendet die App die Summe 1.750 ml mit Basisversion 3 und der Server speichert sie mit Version 4

#### Scenario: Obergrenze

- **GIVEN** für den Tag sind 9.800 ml gespeichert
- **WHEN** eine Mutation die Menge auf 10.001 ml setzen will
- **THEN** lehnt der Server sie als ungültig ab und die Menge bleibt 9.800 ml

#### Scenario: Auf 0 ml zurücksetzen

- **GIVEN** für den Tag sind 800 ml gespeichert
- **WHEN** der Nutzer die Tagesmenge auf 0 ml setzt
- **THEN** speichert das System 0 ml als neue Version und überträgt keinen Löschvorgang

#### Scenario: Veraltete Basisversion

- **GIVEN** die Wassermenge des Tages hat auf dem Server Version 4
- **WHEN** eine Mutation mit Basisversion 3 eintrifft
- **THEN** antwortet der Server mit `stale_base_version` und ändert die Menge nicht

#### Scenario: Zwei Geräte, derselbe Tag

- **GIVEN** zwei Geräte desselben Kontos erfassen offline Wasser für den 25.10.2026
- **WHEN** beide synchronisieren
- **THEN** verwenden beide dieselbe ID, die Zugaben werden addiert, und es entsteht weder ein zweiter Tag noch ein Konflikt

#### Scenario: Zweite ID für einen belegten Tag

- **GIVEN** für den 25.10.2026 ist Wasser unter einer ID gespeichert
- **WHEN** eine Mutation mit einer anderen ID denselben Tag anlegen will
- **THEN** antwortet der Server mit `water_day_exists` statt mit einem Versionskonflikt und ändert nichts

#### Scenario: Falsches Datum für eine bekannte ID

- **GIVEN** die ID eines Tages gehört zum 25.10.2026
- **WHEN** eine Mutation dieselbe ID mit dem 26.10.2026 sendet
- **THEN** antwortet der Server mit `invalid_payload` und ändert nichts

### Requirement: Wassermenge synchronisieren

Die App MUST jede Änderung der Wassermenge atomar mit Mutation-ID in der Outbox des Kontos speichern und offline sofort anzeigen. Ein Pull oder eine Bestätigung zwischen Lesen und Schreiben DARF nicht überschrieben werden. Der Server MUST jede Änderung mit Snapshot im Change-Feed veröffentlichen, damit sie im Datenexport erscheint. Fremde Daten DÜRFEN weder lesbar noch änderbar sein.

#### Scenario: Offline mehrfach tippen

- **GIVEN** das Gerät ist offline und für heute sind 0 ml gespeichert
- **WHEN** der Nutzer nacheinander „+500 ml“, „+500 ml“ und „+300 ml“ tippt
- **THEN** zeigt die Karte sofort 1.300 ml, es wartet genau eine Änderung für den Tag, und nach dem Sync speichert der Server 1.300 ml

#### Scenario: Bestätigung während des Tippens

- **GIVEN** für heute wartet 500 ml auf den Server
- **WHEN** die Bestätigung mit Version 1 genau zwischen Lesen und Schreiben eines Tipps auf „+200 ml“ eintrifft
- **THEN** liest die App neu und sendet 700 ml mit Basisversion 1

#### Scenario: Fremden Tag adressieren

- **GIVEN** Nutzer A kennt die ID der Wassermenge von Nutzer B
- **WHEN** Nutzer A für diese ID Wasser hinzufügt
- **THEN** behandelt der Server sie wie eine nicht vorhandene Ressource und die Menge von Nutzer B bleibt unverändert

#### Scenario: Datenexport

- **GIVEN** der Nutzer hat für zwei Tage Wasser erfasst
- **WHEN** er seine Daten exportiert
- **THEN** enthält der Export beide Tage als Ressource `WaterIntakeDay` mit ihrer aktuellen Menge

### Requirement: Wasser-Karte im Ernährungstag

Ist „Wasser erfassen“ an, SHALL der Ernährungstag unter der Tageskarte eine Karte „Wasser“ zeigen: „Menge / Ziel ml“ deutsch formatiert, ein Fortschrittsbalken und die Schnellknöpfe „+200 ml“, „+300 ml“ und „+500 ml“; einer über der Obergrenze MUST deaktiviert sein. Antippen der Menge SHALL das Sheet „Wasser“ öffnen: Menge korrigieren, Tagesziel setzen, auf 0 ml zurücksetzen. Fehler beim Speichern MUST in der Karte bzw. im offenen Sheet stehen. Bei Textgröße 2 DARF nichts überlaufen.

#### Scenario: Schnellknopf

- **GIVEN** „Wasser erfassen“ ist an, das Ziel ist 2.500 ml und heute sind 750 ml erfasst
- **WHEN** der Nutzer „+500 ml“ tippt
- **THEN** zeigt die Karte „1.250 / 2.500 ml“

#### Scenario: Korrigieren

- **GIVEN** die Karte zeigt „1.300 / 2.500 ml“
- **WHEN** der Nutzer die Menge antippt, 800 eingibt und sichert
- **THEN** schließt das Sheet und die Karte zeigt „800 / 2.500 ml“

#### Scenario: Ungültige Eingabe

- **GIVEN** das Sheet „Wasser“ ist offen
- **WHEN** der Nutzer als Menge 12000 oder als Tagesziel 100 eingibt
- **THEN** zeigt das Feld „Erlaubt sind 0 bis 10.000 ml.“ bzw. „Erlaubt sind 250 bis 10.000 ml.“, „Sichern“ ist gesperrt und nichts wird gespeichert

#### Scenario: Speichern scheitert

- **GIVEN** das Sheet „Wasser“ ist offen und der lokale Speicher lehnt die Änderung ab
- **WHEN** der Nutzer sichert
- **THEN** bleibt das Sheet offen, zeigt den Fehler und die Menge bleibt unverändert

#### Scenario: Grenze erreicht

- **GIVEN** heute sind 9.800 ml erfasst
- **WHEN** der Nutzer die Karte ansieht
- **THEN** sind „+300 ml“ und „+500 ml“ deaktiviert und „+200 ml“ ist verfügbar, weil es genau 10.000 ml ergibt

### Requirement: Wasser im Menü der Ernährung

Das Menü (…) der Ernährung SHALL den Eintrag „Wasser erfassen“ anbieten, eingeschaltet mit Haken (VoiceOver: ausgewählt), standardmäßig aus; ein Tipp schaltet um und bestätigt es. Eine eigene Einstellungsseite MUST entfallen. Das Tagesziel (250 bis 10.000 ml, standardmäßig 2.500 ml) SHALL im Sheet „Wasser“ der Karte stehen. Die Werte MUST gerätelokal und an das angemeldete Konto gebunden gespeichert werden, ohne Sync-Mutation. Ausschalten SHALL nur die Karte ausblenden und Mengen erhalten.

#### Scenario: Standard

- **GIVEN** ein Nutzer hat „Wasser erfassen“ nie eingeschaltet
- **WHEN** er den Ernährungstag öffnet
- **THEN** ist keine Wasser-Karte zu sehen, und im Menü (…) steht „Wasser erfassen“ ohne Haken

#### Scenario: Einschalten mit eigenem Ziel

- **GIVEN** „Wasser erfassen“ ist aus
- **WHEN** der Nutzer im Menü (…) „Wasser erfassen“ tippt, dann die Menge der Karte antippt, als Tagesziel 3000 eingibt und sichert
- **THEN** zeigt der Ernährungstag die Karte mit „0 / 3.000 ml“, und im Menü trägt „Wasser erfassen“ einen Haken

#### Scenario: Anderes Konto

- **GIVEN** Nutzer A hat auf dem Gerät „Wasser erfassen“ eingeschaltet
- **WHEN** sich Nutzer B auf demselben Gerät anmeldet
- **THEN** ist für Nutzer B die Wasser-Karte ausgeblendet

#### Scenario: Nur das Ziel ändern

- **GIVEN** das Sheet „Wasser“ ist offen und die Menge bleibt unverändert
- **WHEN** der Nutzer nur das Tagesziel auf 3000 ändert und sichert
- **THEN** schließt das Sheet mit „Tagesziel gesichert.“, die Karte zeigt „/ 3.000 ml“, und es entsteht keine Sync-Mutation

### Requirement: Rückmeldung im Ernährungstag

Hinzufügen, Sichern, Übernehmen, Entfernen und Archivieren SHALL kurz bestätigt werden: eine Bestätigung oben, die von selbst verschwindet, Haptik und eine VoiceOver-Ansage. Die Bestätigung MUST NOT als bleibende Karte im Tagebuch stehen. Hinweise eines Werkzeugs (etwa „Keine Treffer“) SHALL im Hinzufügen-Sheet beim Werkzeug stehen. Ein Barcode-Treffer SHALL spürbar sein, „nicht gefunden“ als Warnung.

#### Scenario: Eintrag hinzugefügt
- **GIVEN** das Hinzufügen-Sheet zeigt „Salz hinzufügen“ mit „Teelöffel“
- **WHEN** der Nutzer „Salz hinzufügen“ tippt
- **THEN** schließt das Sheet, oben erscheint kurz die Bestätigung „„Salz“ hinzugefügt.“ mit leichter Haptik und verschwindet nach etwa 1,6 Sekunden

#### Scenario: Eintrag gelöscht
- **GIVEN** ein Eintrag im Frühstück
- **WHEN** der Nutzer ihn nach links wischt und das Löschen bestätigt
- **THEN** erscheint kurz „Eintrag entfernt.“ mit Lösch-Haptik

### Requirement: Online-Wege nur mit Anbindung

Ohne Online-Anbindung MUST das Hinzufügen-Sheet die Schnellaktionen „KI-Schätzung“ und „Etikett scannen“ gesperrt zeigen, damit kein Foto erst danach scheitert. Eine Zeile unter den Schnellaktionen SHALL nennen, welche Wege fehlen („KI-Schätzung und Etikett scannen: Nur mit Verbindung.“). Suche, gespeicherte Lebensmittel und der Barcode-Scan bleiben verfügbar; der Scan findet dann nur gespeicherte Lebensmittel.

#### Scenario: Ohne Anbindung
- **GIVEN** der Nutzer ist ohne Online-Anbindung angemeldet
- **WHEN** er das Hinzufügen-Sheet für eine Mahlzeit öffnet
- **THEN** sind „KI-Schätzung“ und „Etikett scannen“ blass und nicht tippbar, darunter steht „KI-Schätzung und Etikett scannen: Nur mit Verbindung.“, und Suchfeld, Barcode-Knopf und Kachel „Barcode“ bleiben verfügbar

### Requirement: Verwerfen und Zurücksetzen mit Rückfrage

Schließt der Nutzer „Eintrag bearbeiten“, „Gericht bearbeiten“, „Vorlage bearbeiten“ oder „Vorschlag prüfen“ mit ungesicherten Änderungen, SHALL die App „Änderungen verwerfen?“ (beim Vorschlag „Vorschlag verwerfen?“) fragen; ohne Änderungen schließt sie sofort. Diese Editoren SHALL modal von unten öffnen, und „Sichern“ SHALL während des Speicherns einen Ladezustand zeigen. „Auf 0 ml zurücksetzen“ und „Schätzung verwerfen“ SHALL rot sein und vorher nachfragen.

#### Scenario: Bearbeitung mit Änderung schließen
- **GIVEN** der Nutzer hat in „Eintrag bearbeiten“ den Namen geändert
- **WHEN** er auf X tippt und in der Rückfrage „Abbrechen“ wählt
- **THEN** bleibt die Seite mit seiner Eingabe offen

#### Scenario: Wasser zurücksetzen
- **GIVEN** das Sheet „Wasser“ zeigt 600 ml
- **WHEN** der Nutzer „Auf 0 ml zurücksetzen“ tippt
- **THEN** fragt die App „Wasser zurücksetzen?“ und setzt erst nach „Zurücksetzen“ auf 0 ml

### Requirement: Ballaststoffe in Durchschnitten und Übersicht

Durchschnitte SHALL Ballaststoffe über Tage mit Angabe mitteln. Die Übersicht SHALL Ballaststoffe wie die Tageskarte zeigen.

#### Scenario: Durchschnitt über Tage mit Angabe
- **GIVEN** sieben erfasste Tage, davon drei mit 20, 25 und 30 g Ballaststoffen und vier ohne Angabe
- **WHEN** der Nutzer die 7-Tage-Durchschnitte öffnet
- **THEN** zeigt die Zeile „Ballaststoffe“ 25 g

### Requirement: Direkte Aktionen bei Gerichten und Vorlagen

Gespeicherte Gerichte SHALL im Hinzufügen-Sheet je eine tonale Werkzeugtaste „+“ (44 × 44 pt) zeigen, die das Gericht in Standardportion zur gewählten Mahlzeit hinzufügt; ein Tipp öffnet die Portion, langes Drücken „Bearbeiten“. Darunter steht „Neues Gericht anlegen“. Die „Bibliothek“ SHALL „Heute als Vorlage speichern“ (sonst mit Datum) anbieten, ohne Einträge deaktiviert mit Grund. Verweise auf das Menü „…“ MUST entfallen; es ist ein Pull-down am Knopf.

#### Scenario: Gericht bearbeiten
- **GIVEN** das gespeicherte Gericht „Overnight Oats“
- **WHEN** der Nutzer im Hinzufügen-Sheet „Gespeicherte Gerichte“ öffnet, lange auf „Overnight Oats“ drückt und „Bearbeiten“ wählt
- **THEN** öffnet der Editor des Gerichts, ohne Umweg über das Menü „…“, und der Tag bleibt unverändert

#### Scenario: Gericht mit Plus hinzufügen
- **GIVEN** das Hinzufügen-Sheet für das Frühstück zeigt „Gespeicherte Gerichte“ mit „Overnight Oats“ (Portion 1×)
- **WHEN** der Nutzer auf „+“ neben „Overnight Oats“ tippt
- **THEN** stehen seine Bestandteile in Standardportion im Frühstück, das Sheet schließt, und die Bestätigung bietet „Rückgängig“ an; VoiceOver nennt die Taste „Overnight Oats, 1 Portion, zum Frühstück hinzufügen“

### Requirement: Mengenschritt nennt das Ziel

Der Mengenschritt SHALL eine große Zahl mit Minus und Plus, die Kalorien und, falls bekannt, das Protein für die gewählte Menge zeigen und im Knopf die Mahlzeit nennen („Zum Frühstück hinzufügen“, „Zu den Snacks hinzufügen“). Er ist nur so hoch wie sein Inhalt; die Kalorien stehen über dem Knopf. Der erste Tipp auf die Zahl markiert sie ganz. Ohne gültige Menge MUST der Knopf deaktiviert sein.

#### Scenario: Mittagessen
- **GIVEN** das Hinzufügen-Sheet für das Mittagessen
- **WHEN** der Nutzer „Hafer Flocken“ antippt
- **THEN** heißt der Knopf „Zum Mittagessen hinzufügen“

#### Scenario: Ungültige Menge
- **GIVEN** der Mengenschritt für „Hafer Flocken“
- **WHEN** der Nutzer die Zahl antippt und sie löscht
- **THEN** ist „Zum Mittagessen hinzufügen“ deaktiviert

### Requirement: Mahlzeit wie zuletzt übernehmen

Eine leere Mahlzeit von heute SHALL „Wie gestern“ bzw. „Wie am <Wochentag>“ anbieten, wenn dieselbe Mahlzeit an einem der sechs Tage davor Einträge hatte und keine Tagesvorlage vorgeschlagen wird. Die Zeile nennt die Lebensmittel und die Kalorien; erst „Übernehmen“ kopiert die Einträge mit Menge, Stückzahl und Quelle ans Ende der Mahlzeit und bestätigt es.

#### Scenario: Frühstück wie gestern
- **GIVEN** gestern gab es zum Frühstück Vollkornbrot und Hühnerei, heute ist das Frühstück leer
- **WHEN** der Nutzer beim Frühstück „Übernehmen“ tippt
- **THEN** stehen beide Einträge mit den Mengen von gestern im heutigen Frühstück und die App bestätigt „Frühstück wie gestern übernommen.“

### Requirement: Mahlzeit nach Tageszeit vorwählen

Das Plus der Ernährung SHALL für heute die Mahlzeit nach der Tageszeit vorwählen (bis 10:30 Frühstück, bis 14:30 Mittagessen, bis 17:00 Snacks, bis 22:00 Abendessen, sonst Snacks), außer der Nutzer hat in den letzten 45 Minuten selbst eine Mahlzeit gewählt.

#### Scenario: Mittags
- **GIVEN** es ist 12:40 und der Nutzer hat heute noch keine Mahlzeit gewählt
- **WHEN** er das Plus der Ernährung tippt
- **THEN** ist „Mittag“ gewählt

### Requirement: Barcode direkt scannen

Die Kachel „Barcode“ und der Barcode-Knopf im Suchfeld der Startseite SHALL sofort die Kamera öffnen, auch ohne Online-Anbindung; während einer Online-Aktion MUST beide gesperrt sein. Ein Treffer führt direkt in den Mengenschritt. Ohne Treffer zeigt die Seite „Produkt nicht gefunden“ bzw. ohne Verbindung „Offline nicht gefunden“ mit dem Barcode, der Hauptaktion „Als eigenes Lebensmittel anlegen“, „Erneut scannen“ und „Manuell erfassen“. Abbrechen führt zur Startseite.

#### Scenario: Produkt nicht gefunden
- **GIVEN** der gescannte Barcode ist unbekannt
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Produkt nicht gefunden“ mit dem Barcode und bietet „Als eigenes Lebensmittel anlegen“, „Erneut scannen“ und „Manuell erfassen“ an

#### Scenario: Barcode-Knopf im Suchfeld
- **GIVEN** die Startseite des Hinzufügen-Sheets mit Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf rechts im Suchfeld tippt
- **THEN** öffnet sich sofort die Kamera wie bei der Kachel „Barcode“

#### Scenario: Barcode-Knopf ohne Verbindung
- **GIVEN** die Startseite des Hinzufügen-Sheets ohne Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf im Suchfeld tippt
- **THEN** öffnet sich die Kamera wie bei der Kachel „Barcode“, und VoiceOver nennt den Knopf „Barcode scannen“

#### Scenario: Offline nicht gefunden
- **GIVEN** der Nutzer ist offline und hat kein gespeichertes Lebensmittel mit dem gescannten Barcode
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Offline nicht gefunden“ mit denselben Aktionen, ohne einen Aufruf an Open Food Facts

#### Scenario: Verbindung während der Sitzung verloren
- **GIVEN** die App wurde online gestartet, die Verbindung ist inzwischen weg, und kein gespeichertes Lebensmittel trägt den gescannten Barcode
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Offline nicht gefunden“ mit „Als eigenes Lebensmittel anlegen“ statt eines Fehlers

### Requirement: Aufnahme endet mit dem Formular

Schließt der Nutzer das Hinzufügen-Sheet oder das Formular „Eigenes Lebensmittel“, während Kamera, Mediathek oder Scanner noch kein Ergebnis geliefert haben, SHALL die App die dort begonnene Aufnahme aufgeben. Foto, Etikett und Barcode MUST danach sofort wieder nutzbar sein. Ein später eintreffendes Foto MUST NOT gesendet werden. Eine schon laufende Anfrage an den Server läuft weiter.

#### Scenario: Neuer Versuch, während iOS noch lädt
- **GIVEN** der Nutzer hat für eine Schätzung ein Foto gewählt, das iOS erst aus iCloud lädt, und das Sheet geschlossen
- **WHEN** er es erneut öffnet und ein Foto wählt oder einen Barcode scannt
- **THEN** startet die neue Aufnahme sofort

#### Scenario: Foto kommt nach dem Schließen
- **GIVEN** das Sheet ist geschlossen, und iOS lädt das gewählte Foto noch
- **WHEN** das Foto eintrifft
- **THEN** sendet die App es nicht und zeigt keine Schätzung

#### Scenario: Zweiter Tipp bei offener Aufnahme
- **GIVEN** das Sheet ist offen, und die Aufnahme läuft
- **WHEN** der Nutzer eine weitere startet
- **THEN** läuft die erste unverändert weiter

### Requirement: Tagebuch nach längerer Pause wieder heute

War die App mindestens 30 Minuten im Hintergrund, SHALL das Ernährungstagebuch bei der Rückkehr heute zeigen, auch wenn vorher bewusst ein anderer Tag gewählt war; ein offenes Sheet oder Vollbild und eine kürzere Pause lassen den Tag unverändert.

#### Scenario: Frühstück nach einem nachgetragenen Abend
- **GIVEN** der Nutzer hat um 22 Uhr den Vortag gewählt, um etwas nachzutragen, und die App in den Hintergrund geschickt
- **WHEN** er sie am nächsten Morgen wieder öffnet
- **THEN** zeigt das Tagebuch heute

#### Scenario: Kurze Pause
- **GIVEN** der Nutzer hat gestern gewählt
- **WHEN** er für zehn Minuten in eine andere App wechselt und zurückkehrt
- **THEN** zeigt das Tagebuch weiter gestern

### Requirement: Zuletzt verwendet mit einem Tipp

In Mahlzeiten des Tages SHALL jede Zeile von „Zuletzt verwendet“ rechts eine Werkzeugtaste „+“ (44 × 44 pt, Radius 12) zeigen. Sie MUST die genannte gewohnte Menge (Gramm oder Stück, mit Quelle) ohne Mengenschritt in die gewählte Mahlzeit eintragen und mit Haptik und „<Name> · <Menge> <zur Mahlzeit> hinzugefügt.“ bestätigen. Während eines Speicherns ist „+“ gesperrt. Bestandteile eines Gerichts erhalten kein „+“.

#### Scenario: Skyr zu den Snacks
- **GIVEN** „Skyr natur“ steht mit 250 g · 158 kcal unter „Zuletzt verwendet“ im Hinzufügen-Sheet für die Snacks
- **WHEN** der Nutzer bei „Skyr natur“ auf „+“ tippt
- **THEN** enthalten die Snacks einen Eintrag Skyr natur mit 250 g, das Sheet ist geschlossen und die App bestätigt „Skyr natur · 250 g zu den Snacks hinzugefügt.“

#### Scenario: Plus mit VoiceOver
- **GIVEN** „Skyr natur“ steht mit 250 g unter „Zuletzt verwendet“ im Hinzufügen-Sheet für die Snacks
- **WHEN** VoiceOver das „+“ der Zeile erreicht
- **THEN** liest es „Skyr natur, 250 Gramm, zu den Snacks hinzufügen“

#### Scenario: Plus im Modus Mehrere hinzufügen
- **GIVEN** das Hinzufügen-Sheet ist im Modus „Mehrere hinzufügen“
- **WHEN** der Nutzer in „Zuletzt verwendet“ auf „+“ tippt
- **THEN** ist der Eintrag gespeichert und bestätigt, und das Sheet bleibt auf der Liste offen

#### Scenario: Speichern über Plus scheitert
- **GIVEN** das lokale Speichern schlägt fehl
- **WHEN** der Nutzer in „Zuletzt verwendet“ auf „+“ tippt
- **THEN** bleibt das Sheet auf der Startseite offen und zeigt den Fehler

#### Scenario: Bestandteile eines Gerichts
- **GIVEN** der Nutzer fügt einem Gericht einen Bestandteil hinzu
- **WHEN** er „Zuletzt verwendet“ ansieht
- **THEN** hat keine Zeile ein „+“, und ein Tipp auf eine Zeile öffnet den Mengenschritt

### Requirement: Zuletzt verwendet auf der Startseite

„Zuletzt verwendet“ SHALL auf der Startseite bis zu fünf Lebensmittel zeigen, auch manuell erfasste, die der gewählten Mahlzeit zuerst, jeweils mit der zuletzt eingetragenen Menge, ihren Kalorien und „+“. Gibt es mehr, SHALL „Alle anzeigen“ die vollständige Liste öffnen.

#### Scenario: Mehr als fünf Lebensmittel
- **GIVEN** es gibt sieben zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** stehen fünf davon mit Menge, Kalorien und „+“ unter „Zuletzt verwendet“, und „Alle anzeigen“ öffnet alle sieben

### Requirement: Fertig nur ohne eigene Hauptaktion

Im Modus „Mehrere hinzufügen“ SHALL „Fertig“ als Signal-Kopftaste im Kopf der Seiten ohne eigene Hauptaktion stehen (Startseite, Zuletzt verwendet, Suche, Gespeicherte Lebensmittel, Gespeicherte Gerichte). Seiten mit eigener gefüllter Hauptaktion (Menge, Manuell, Salz, Etikett, Schätzen, Barcode) MUST kein „Fertig“ zeigen.

#### Scenario: Manuell ohne Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ auf der Startseite offen
- **WHEN** der Nutzer „Manuell“ öffnet
- **THEN** zeigt der Kopf kein „Fertig“, und „Hinzufügen“ ist die einzige gefüllte Aktion

#### Scenario: Zurück zur Startseite
- **GIVEN** das Sheet zeigt im Modus „Mehrere hinzufügen“ die Seite „Manuell“
- **WHEN** der Nutzer „Zurück“ tippt
- **THEN** steht „Fertig“ wieder im Kopf und schließt bei einem Tipp das Sheet

#### Scenario: Gespeicherte Lebensmittel mit Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** stehen im Kopf „+“ für ein neues Lebensmittel und „Fertig“

### Requirement: Stückangabe in Formularen

Ein Stückgewicht SHALL aus Open Food Facts, der KI-Schätzung, der manuellen Eingabe oder einem früheren Eintrag stammen können. Im manuellen Formular, beim Bearbeiten eines Eintrags und bei Bestandteilen eines Gerichts SHALL „In Stück angeben“ Stückgewicht und Anzahl einblenden. Sind beide gültig, MUST „Menge“ als Ergebniszeile „= <Gramm> g“ statt als Eingabefeld erscheinen. Ausgeschaltet entfällt nur die Anzahl; die berechnete Menge bleibt im Feld und lässt sich wieder tippen.

#### Scenario: Stückangabe ausschalten
- **GIVEN** das manuelle Formular mit „In Stück angeben“, 50 g pro Stück und der Anzahl 4
- **WHEN** der Nutzer „In Stück angeben“ ausschaltet
- **THEN** steht 200 im Feld „Menge“, und die Gramm lassen sich wieder tippen

#### Scenario: Eintrag in Stück bearbeiten
- **GIVEN** ein Eintrag mit 4 Stück zu je 50 g
- **WHEN** der Nutzer ihn bearbeitet
- **THEN** ist „In Stück angeben“ an, und „Menge“ zeigt „= 200 g“ statt eines Eingabefelds, ohne Formel-Fußnote

### Requirement: Mahlzeitkopf mit Hinzufügen

Jede Mahlzeit im Tab „Essen“ SHALL einen Kopf mit ihrem Namen als Überschrift in Geist, den Kalorien und ganz rechts einer tonalen Werkzeugtaste „+“ (44 × 44 pt, kein Signal) zeigen. „+“ SHALL das Hinzufügen-Sheet mit dieser Mahlzeit öffnen. Die Zeile „Hinzufügen“ am Ende der Mahlzeit MUST entfallen; Einträge stehen in 600. Passen Name und Kalorien nicht neben „+“, SHALL der Kopf die Kalorien unter den Namen stellen, statt den Namen zu brechen.

#### Scenario: Snacks über den Kopf ergänzen
- **GIVEN** es ist 10 Uhr, das Tagebuch zeigt heute
- **WHEN** der Nutzer im Kopf der Snacks auf „+“ tippt
- **THEN** öffnet das Hinzufügen-Sheet mit „Snacks“ gewählt, nicht mit dem Frühstück der Tageszeit

#### Scenario: Plus mit VoiceOver
- **GIVEN** VoiceOver ist an
- **WHEN** der Nutzer den Kopf des Frühstücks durchstreicht
- **THEN** liest VoiceOver „Frühstück, 380 kcal“ als Überschrift und danach „Zum Frühstück hinzufügen“ als Taste mit der Aktion „Mehrere hinzufügen“

#### Scenario: Leere Mahlzeit mit Vorschlag
- **GIVEN** gestern gab es Lachsfilet zum Abendessen, heute ist das Abendessen leer
- **WHEN** der Nutzer das Abendessen ansieht
- **THEN** stehen der Kopf „Abendessen · 0 kcal“ mit „+“ und darunter „Wie gestern“ mit „Übernehmen“, aber keine Zeile „Hinzufügen“

#### Scenario: Große Schrift auf kleinem Gerät
- **GIVEN** Textgröße 2,0 auf einem 320 pt breiten Gerät
- **WHEN** der Nutzer zum Mittagessen scrollt
- **THEN** steht „Mittagessen“ ungebrochen in einer Zeile, die Kalorien stehen darunter, „+“ bleibt 44 × 44 pt, und nichts läuft über

### Requirement: Makros der Portion

Der Mengenschritt SHALL Protein hervorgehoben neben den Kalorien zeigen, mit Farbmarke vor dem Namen, und darunter eine Zeile mit den übrigen Makros der gewählten Menge: Kohlenhydrate und Fett in fester Reihenfolge, je mit Farbmarke (8 × 8 pt) vor Name und Gramm, nur bekannte. Protein MUST NOT doppelt stehen. Die Farbe MUST NOT allein informieren; Name und Wert stehen als Text. VoiceOver SHALL die Zeile als ein Element ohne die Marken lesen. Ändert der Nutzer die Menge, folgen die Werte.

#### Scenario: Skyr für die Snacks
- **GIVEN** „Skyr natur“ hat je 100 g 10 g Protein, 20 g Kohlenhydrate und 5 g Fett
- **WHEN** der Nutzer ihn mit 250 g im Mengenschritt öffnet
- **THEN** steht „25 g Protein“ hervorgehoben neben den Kalorien, die Zeile darunter zeigt „Kohlenhydrate 50 g“ und „Fett 12,5 g“ je mit Farbmarke, und VoiceOver liest sie als „Makros dieser Menge: Kohlenhydrate 50 Gramm, Fett 12,5 Gramm“

#### Scenario: Nur bekannte Makros
- **GIVEN** ein Lebensmittel kennt nur Kohlenhydrate
- **WHEN** der Mengenschritt öffnet
- **THEN** steht nur „Kohlenhydrate“ mit Farbmarke in der Zeile; kennt es nur Protein, entfällt die Zeile

### Requirement: Rückgängig nach schnellem Hinzufügen

Fügt der Nutzer ohne Zwischenschritt hinzu („+“ in „Zuletzt verwendet“, „+“ bei einem gespeicherten Gericht, „Wie gestern · Übernehmen“) oder im Modus „Mehrere hinzufügen“, SHALL die Bestätigung „Rückgängig“ anbieten. „Rückgängig“ SHALL genau die dabei angelegten Einträge über den gewohnten Lösch-Pfad entfernen, auch nach einem Tageswechsel, und das bestätigen; ein zweiter Tipp MUST NOT mehr entfernen. Ein einzelner Eintrag über den Mengenschritt bleibt ohne Aktion.

#### Scenario: Skyr zurücknehmen
- **GIVEN** heute steht schon „Skyr natur · 250 g“ in den Snacks
- **WHEN** der Nutzer Skyr über „+“ in „Zuletzt verwendet“ erneut hinzufügt und in der Bestätigung „Rückgängig“ tippt
- **THEN** steht nur der frühere Skyr in den Snacks, und „Eintrag entfernt.“ erscheint

#### Scenario: Wie gestern zurücknehmen
- **GIVEN** das Frühstück von heute ist leer, gestern gab es Hühnerei und Haferflocken
- **WHEN** der Nutzer bei „Wie gestern“ „Übernehmen“ und danach in der Bestätigung „Rückgängig“ tippt
- **THEN** sind beide übernommenen Einträge wieder weg, „2 Einträge entfernt.“ erscheint, und „Wie gestern“ steht wieder im Frühstück

#### Scenario: Letzten von mehreren zurücknehmen
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“, Skyr und danach Nudeln sind hinzugefügt
- **WHEN** der Nutzer in der Bestätigung zu den Nudeln „Rückgängig“ tippt
- **THEN** sind nur die Nudeln entfernt, Skyr bleibt, und das Sheet bleibt offen

#### Scenario: Doppeltipp
- **GIVEN** die Bestätigung eines schnellen Hinzufügens zeigt „Rückgängig“
- **WHEN** der Nutzer zweimal schnell darauf tippt
- **THEN** wird genau einmal entfernt, und es erscheint kein Fehler

### Requirement: Uhrzeit je Eintrag

Jeder Ernährungseintrag SHALL eine lokale Uhrzeit mit Minutengenauigkeit tragen. Ein neuer Eintrag für heute MUST ohne Änderung die aktuelle Uhrzeit erhalten, für andere Tage die Standardzeit seiner Mahlzeit (Frühstück 08:00, Mittagessen 12:00, Abendessen 19:00, Snacks 15:00). Der Nutzer SHALL die Uhrzeit beim Erfassen und im Bearbeiten-Sheet ändern können. Mahlzeit und Position MUST weiterhin Gruppierung und Reihenfolge bestimmen.

#### Scenario: Eintrag für heute
- **GIVEN** es ist 14:37 und der Nutzer erfasst Skyr im Frühstück für heute
- **WHEN** er die Uhrzeit nicht ändert
- **THEN** trägt der Eintrag 14:37 und steht weiter im Frühstück

#### Scenario: Eintrag für gestern
- **GIVEN** der Nutzer erfasst für gestern Reis im Abendessen
- **WHEN** er die Uhrzeit nicht ändert
- **THEN** trägt der Eintrag 19:00

#### Scenario: Uhrzeit ändern
- **GIVEN** ein Eintrag mit 08:00
- **WHEN** der Nutzer im Bearbeiten-Sheet 09:15 wählt
- **THEN** zeigt die Eintragszeile 09:15 und der Eintrag wird mit 09:15 synchronisiert

#### Scenario: Bestehende Einträge nach dem Update
- **GIVEN** vor dem Update je ein Eintrag in allen vier Mahlzeiten
- **WHEN** die Migration läuft
- **THEN** tragen sie 08:00, 12:00, 19:00 und 15:00

### Requirement: Uhrzeit bedienbar und lesbar

Die Zeitwahl MUST mit VoiceOver bedienbar sein und ihren Wert ansagen. Die Eintragszeile MUST die Uhrzeit auch bei großer Schrift ohne Überlauf zeigen.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2
- **WHEN** der Nutzer einen Tag mit Einträgen öffnet
- **THEN** ist die Uhrzeit jeder Zeile lesbar und nichts läuft über

### Requirement: Koffein je Eintrag und Tag

Einträge, Tagesvorlagen-Einträge und Gerichtsbestandteile SHALL optional Koffein in mg pro 100 g speichern. Das System SHALL Koffein mit der Menge skalieren und zur Tagessumme addieren. Einträge ohne Angabe MUST NOT als 0 mg zählen. Werte unter 0 oder über 100 000 mg pro 100 g MUST abgelehnt werden. Das Formular SHALL ein Feld „Koffein (mg pro 100 g)“ unter Ballaststoffe und Salz anbieten.

#### Scenario: Espresso mit Angabe
- **GIVEN** Espresso mit 133 mg Koffein pro 100 g
- **WHEN** der Nutzer 60 g einträgt
- **THEN** zählt der Eintrag 79,8 mg Koffein zur Tagessumme

#### Scenario: Eintrag ohne Angabe
- **GIVEN** ein Eintrag ohne Koffeinangabe und ein Espresso mit 80 mg Koffein
- **WHEN** die Tagessumme berechnet wird
- **THEN** beträgt sie 80 mg Koffein

#### Scenario: Ungültiger Wert
- **WHEN** die App oder der Server −1 oder 100 001 mg Koffein pro 100 g speichern soll
- **THEN** wird der Eintrag nicht gespeichert und das Feld als ungültig gemeldet

### Requirement: Koffein-Abbaukurve

App und Server SHALL die Restmenge zum Zeitpunkt t als Σ dᵢ · 0,5^((t − tᵢ) / h) über alle Einträge mit Koffein und t − 7 Tage ≤ tᵢ ≤ t berechnen, mit Wanduhrzeit über Kalendertage ohne Sommerzeitkorrektur, gerundet auf ganze mg (0,5 aufrunden). Eine Schlafenszeit vor 12:00 MUST als nach Mitternacht gelten. Beide MUST die Fixture `contracts/fixtures/caffeine-curve.json` erfüllen.

#### Scenario: Beispiel
- **GIVEN** 150 mg Koffein um 15:00 und eine Halbwertszeit von 5 h
- **WHEN** die Restmenge berechnet wird
- **THEN** beträgt sie um 20:00 75 mg und um 01:00 des Folgetags 38 mg

#### Scenario: Restkoffein vom Vortag
- **GIVEN** 200 mg um 22:00 am Vortag und am gewählten Tag kein Koffein
- **WHEN** die Kurve des gewählten Tags berechnet wird
- **THEN** beginnt sie um 00:00 mit 152 mg

#### Scenario: Älteres Restkoffein
- **GIVEN** 200 mg um 22:00 zwei Tage vor dem gewählten Tag, Halbwertszeit 10 h, am gewählten Tag kein Koffein
- **WHEN** die Kurve des gewählten Tags berechnet wird
- **THEN** beginnt sie um 00:00 mit 33 mg

#### Scenario: Fenstergrenze
- **GIVEN** 1000 mg genau sieben Tage vor 00:00 des gewählten Tags, Halbwertszeit 10 h
- **WHEN** die unrunde Restmenge berechnet wird
- **THEN** zählt die Dosis um 00:00 noch (etwa 0,0088 mg) und ab 00:01 nicht mehr (0 mg)

### Requirement: Koffein im Ernährungstag

Der Ernährungstag SHALL direkt unter der Tageskarte eine eigene Zeile „Koffein“ mit Tagessumme und „zur Schlafenszeit ~X mg“ zeigen, nur wenn der Tag Koffein enthält oder um 00:00 gerundet mehr als 0 mg Restkoffein wirken. Tippen MUST ein Sheet öffnen mit dem wisch- und zoombaren Koffeinverlauf, der beim Öffnen den Tag von 00:00 bis 24:00 zeigt (bei Schlafenszeit nach Mitternacht bis Schlafenszeit + 1 h), mit Schlafenszeit, Toleranzlinie und immer dem Schätzungshinweis.

#### Scenario: Zeile und Sheet
- **GIVEN** heute 16:00, ein Tag mit 150 mg um 15:00, Halbwertszeit 5 h, Schlafenszeit 23:00
- **WHEN** der Nutzer den Tag öffnet und die Zeile antippt
- **THEN** zeigt die Zeile „150 mg“ und „zur Schlafenszeit ~49 mg“ und das Sheet Kurve, Schlafenszeit, Toleranzlinie und „Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell (etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische Aussage.“

#### Scenario: Kein Koffein
- **GIVEN** der Tag enthält kein Koffein und um 00:00 wirkt gerundet kein Restkoffein
- **WHEN** der Nutzer den Tag öffnet
- **THEN** zeigt der Ernährungstag keine Zeile „Koffein“

#### Scenario: Restkoffein ohne eigene Einträge
- **GIVEN** ein Tag ohne Einträge, drei Tage zuvor 400 mg um 20:00, Halbwertszeit 10 h
- **WHEN** der Nutzer den Tag öffnet
- **THEN** zeigt der Ernährungstag die Zeile „Koffein“, weil um 00:00 noch etwa 11 mg wirken

### Requirement: Koffein-Hinweise

Das Sheet SHALL unter der Kurve genau einen Satz mit gerundeter Restmenge R zur Schlafenszeit und Toleranz T zeigen: bei R > T „über deiner Toleranz“ mit Symbol und Folgen für Einschlafen und Tiefschlaf, sonst „unter deiner Toleranz“; heute und künftig „voraussichtlich“, vergangene Tage „rechnerisch“. Über 400 mg Tagessumme SHALL es auf den BfR/EFSA-Richtwert hinweisen. VoiceOver MUST die Kurve zusammenfassen; bei großer Schrift MUST das Sheet scrollen.

#### Scenario: Tagesmenge
- **GIVEN** ein Tag mit 401 mg Koffein
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt es den 400-mg-Hinweis, bei genau 400 mg nicht

#### Scenario: VoiceOver
- **GIVEN** 150 mg um 15:00, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** VoiceOver das Diagramm erreicht
- **THEN** liest es Tagessumme 150 mg, zur Schlafenszeit etwa 49 mg und Toleranz 30 mg

#### Scenario: Über der Toleranz heute
- **GIVEN** heute, Restmenge zur Schlafenszeit 60 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** steht unter der Kurve mit Warnsymbol „Zur Schlafenszeit sind voraussichtlich noch etwa 60 mg aktiv, über deiner Toleranz von 30 mg. Das kann Einschlafen und Tiefschlaf beeinträchtigen.“

#### Scenario: Gleichstand zählt als unter
- **GIVEN** heute, Restmenge zur Schlafenszeit 30 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** steht dort ohne Warnsymbol „Zur Schlafenszeit voraussichtlich etwa 30 mg, unter deiner Toleranz von 30 mg.“

#### Scenario: Vergangener Tag
- **GIVEN** gestern, Restmenge zur Schlafenszeit 60 mg bzw. 20 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet von gestern öffnet
- **THEN** steht dort „Zur Schlafenszeit waren rechnerisch noch etwa 60 mg aktiv, über deiner Toleranz von 30 mg. Das konnte Einschlafen und Tiefschlaf beeinträchtigen.“ bzw. „Zur Schlafenszeit rechnerisch etwa 20 mg, unter deiner Toleranz von 30 mg.“

### Requirement: Koffein und Schlaf

Das Koffein-Sheet SHALL unter dem Tageshinweis und über dem Schätzungshinweis einen einklappbaren Bereich „Wie wirkt Koffein auf den Schlaf?“ zeigen, bei jedem Öffnen eingeklappt. Ausgeklappt MUST er die mittleren Studienwerte nach Gardiner et al. 2023, die Abstände Kaffee ≈ 9 h und Pre-Workout ≈ 13 h, „Durchschnittswerte aus Studien, nicht deine persönliche Wirkung.“ und die Quelle zeigen. Das Sheet MUST NOT persönliche Minutenangaben zum Schlaf machen.

#### Scenario: Auf- und zuklappen
- **GIVEN** ein Tag mit Koffein
- **WHEN** der Nutzer das Sheet öffnet, den Bereich antippt und erneut antippt
- **THEN** ist er zuerst eingeklappt, zeigt dann Gesamtschlafzeit −45 min, Schlafeffizienz −7 %, Einschlaflatenz +9 min, Wachzeit nach dem Einschlafen +12 min, leichter Schlaf (N1) +6,1 min, Tiefschlaf (N3/N4) −11,4 min, die beiden Abstände, den Durchschnittshinweis und die Quelle, und ist danach wieder eingeklappt; VoiceOver liest den Zustand eingeklappt bzw. ausgeklappt

#### Scenario: Erneut öffnen
- **GIVEN** der Bereich war ausgeklappt
- **WHEN** der Nutzer das Sheet schließt und wieder öffnet
- **THEN** ist der Bereich eingeklappt

### Requirement: Koffein ohne weiteres Koffein und mit Geplantem

App und Server SHALL eine Hauptlinie M „Ohne weiteres Koffein“ (nur Einträge bis jetzt) und eine Linie P „Mit Geplantem“ (alle Einträge, auch nach jetzt) rechnen; bis jetzt sind beide gleich. Tageswerte (Restmenge zur Schlafenszeit, Toleranzhinweis, Zeile, `get_caffeine`) MUST für heute und vergangene Tage M nutzen, für künftige Tage P. Die Tagessumme MUST alle Einträge des Tags zählen.

#### Scenario: Jetzt-Trennung
- **GIVEN** heute 12:00, geloggt 100 mg um 08:00 und 100 mg um 16:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** Zeile und Sheet den heutigen Tag zeigen
- **THEN** steht „zur Schlafenszeit ~13 mg“ mit Hinweis „unter deiner Toleranz“, und „Mit Geplantem“ ergibt zur Schlafenszeit 50 mg

#### Scenario: Künftiger Tag
- **GIVEN** heute 12:00 mit 100 mg um 08:00, morgen 200 mg um 09:00, Halbwertszeit 5 h, Schlafenszeit 23:00
- **WHEN** der Nutzer den morgigen Tag öffnet
- **THEN** zeigen Zeile und Hinweis zur Schlafenszeit etwa 29 mg mit „voraussichtlich“

### Requirement: Koffein-Kennzahlen

Das Koffein-Sheet SHALL in Woche und Monat unter der Kurve die Gruppe „Kennzahlen“ mit dem Titel der gezählten Tage zeigen: Ø Koffeinspiegel, Nächte über Toleranz, Tage nie bei 0 mg und Ø Tagessumme über die 7 bzw. 30 Tage, deren Mittag im Ausschnitt liegt, aktualisiert nach dem Ausrollen. Sie MUST nur geloggte Einträge bis jetzt ab 00:00 des frühesten Koffein-Tags zählen, wie `contracts/fixtures/caffeine-metrics.json` rechnen und ohne medizinische Bewertung bleiben.

#### Scenario: Rechenbeispiel
- **GIVEN** frühester Koffein-Tag Montag, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg, jetzt Mittwoch 12:00; Montag 300 mg um 08:00, Dienstag 100 mg um 08:00; gewählt ist Mittwoch
- **WHEN** der Nutzer das Koffein-Sheet in der Zoomstufe Woche öffnet und die gezählten Tage Montag bis Mittwoch enthalten
- **THEN** zeigt die Gruppe „Kennzahlen“ Ø Koffeinspiegel ~48 mg, Nächte über Toleranz 1 von 2, Tage nie bei 0 mg 1 von 2 und Ø Tagessumme 200 mg an 2 Tagen mit Koffein

#### Scenario: Ausblenden
- **GIVEN** die gezählten Tage liegen vollständig vor dem ersten Koffein-Tag oder in der Zukunft, oder die Zoomstufe ist Tag
- **WHEN** das Sheet den Ausschnitt zeigt
- **THEN** fehlt die Gruppe „Kennzahlen“

#### Scenario: Geplantes zählt nicht
- **GIVEN** ein Eintrag mit Koffein liegt nach jetzt
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ändert er keine Kennzahl

#### Scenario: Leere Zählungen
- **GIVEN** in den gezählten Tagen ist bis jetzt noch keine Schlafenszeit erreicht und kein Tag abgeschlossen, und kein Eintrag mit Koffein liegt im Intervall
- **WHEN** das Sheet die Kennzahlen zeigt
- **THEN** fehlen die Zeilen „Nächte über Toleranz“ und „Tage nie bei 0 mg“, und „Ø Tagessumme“ zeigt „Kein Koffein“

#### Scenario: VoiceOver
- **WHEN** VoiceOver die Zeile „Ø Koffeinspiegel“ liest
- **THEN** sagt es „Durchschnittlicher Koffeinspiegel“ statt „Ø“, und die Fußnote nennt Schätzung, Zeitraum bis jetzt und keine medizinische Aussage

### Requirement: Durchgehender Koffeinverlauf

Die Kurve im Koffein-Sheet SHALL in Tag, Woche und Monat (Segment und Pinch) ein durchgehender Streifen sein, der mit Schwung frei wischbar ist und nicht einrastet. Der Ausschnitt MUST 24 h (bis Schlafenszeit + 1 h, wenn sie nach Mitternacht liegt), 7 × 24 h bzw. 30 × 24 h lang sein. Die Y-Achse MUST links fest stehen und sich erst nach dem Ausrollen an den Ausschnitt anpassen. Tage MUST blockweise nachgeladen werden; Zahlen und Hinweise MUST beim gewählten Tag bleiben.

#### Scenario: Wischen über Mitternacht
- **GIVEN** das Sheet ist für einen Tag mit Koffein in „Tag“ geöffnet
- **WHEN** der Nutzer den Ausschnitt auf 15:00 bis 15:00 am Folgetag wischt
- **THEN** zeigt die Kurve ohne Lücke, mit einer Y-Achse und einer Datumslinie bei 00:00 den Verlauf, bleibt dort stehen, und Tagessumme und Tageshinweis bleiben die des gewählten Tags

#### Scenario: Zurück zum gewählten Tag
- **GIVEN** der Ausschnitt zeigt in „Tag“ nicht den gewählten Tag in der Mitte bzw. in Woche/Monat den gewählten Tag nicht unter den gezählten Tagen
- **WHEN** der Nutzer „Zu …“ antippt
- **THEN** zeigt die Kurve 00:00–24:00 des gewählten Tags bzw. dessen Mittag in der Mitte, bei reduzierter Bewegung ohne Animation

#### Scenario: Skala nach dem Ausrollen
- **GIVEN** der Nutzer wischt in einen Ausschnitt mit höherem Höchstwert
- **WHEN** der Ausschnitt ausgerollt ist
- **THEN** passt sich die Y-Achse in 250 ms an den Ausschnitt an, während des Wischens bleibt sie stehen, bei reduzierter Bewegung wechselt sie ohne Übergang

### Requirement: Grenzen des Koffeinverlaufs

Der Ausschnitt SHALL links frühestens um 00:00 des frühesten Koffein-Tags (spätestens des gewählten Tags) beginnen und rechts spätestens um 24:00 des spätesten Tags mit jetzt, letztem geplantem Eintrag oder gerundetem Wert > 0 enden, mindestens am Kurvenende des gewählten Tags. Darüber hinaus MUST er zurückfedern. Ist der Verlauf kürzer als der Ausschnitt, MUST dieser rechts enden.

#### Scenario: Grenzen
- **GIVEN** der früheste Koffein-Eintrag liegt am gewählten Tag
- **WHEN** der Nutzer weiter in die Vergangenheit wischt
- **THEN** federt die Kurve zurück, und der Ausschnitt beginnt um 00:00 des gewählten Tags

#### Scenario: Kurzer Verlauf
- **GIVEN** der Verlauf reicht nur über zwei Tage
- **WHEN** der Nutzer die Woche zeigt und wischt
- **THEN** endet der Ausschnitt an der rechten Grenze und federt in beide Richtungen zurück

### Requirement: Titel und gezählte Tage des Koffeinverlaufs

Der Titel SHALL in „Tag“ den Tag in der Mitte des Ausschnitts nennen. In Woche und Monat MUST er die 7 bzw. 30 ganzen Kalendertage nennen, deren Mittag (12:00) im Ausschnitt liegt, und sich nach dem Ausrollen aktualisieren.

#### Scenario: Mittagsregel
- **GIVEN** die Zoomstufe ist Woche
- **WHEN** der Ausschnitt um Do., 3. Dez. 12:00 bzw. 12:01 beginnt
- **THEN** lautet der Titel „3.–9. Dez.“ bzw. „4.–10. Dez.“

### Requirement: Linien und Zugänglichkeit des durchgehenden Koffeinverlaufs

Der Verlauf SHALL ab jetzt die Hauptlinie durchgezogen und „Mit Geplantem“ gestrichelt in Sekundärfarbe zeigen, letzteres nur bei abweichenden Einträgen nach jetzt im Ausschnitt und dann mit Legende; dazu eine beschriftete Linie „Jetzt“. Werte unter 0,5 mg MUST auf der Nulllinie liegen. VoiceOver MUST den Ausschnitt um eine Länge verschieben können, und Lade- und Fehlerzustand MUST je Ausschnitt erscheinen.

#### Scenario: Geplante Einträge
- **GIVEN** heute 12:00 mit 100 mg um 08:00 und 100 mg um 16:00
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve ab 12:00 die Hauptlinie durchgezogen, „Mit Geplantem“ gestrichelt mit Sprung um 16:00 und die Legende

#### Scenario: Keine geplanten Einträge
- **GIVEN** heute ohne Einträge nach jetzt
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve weder gestrichelte Linie noch Legende

#### Scenario: VoiceOver auf anderem Ausschnitt
- **GIVEN** VoiceOver ist an und die Kurve zeigt nicht den gewählten Tag
- **WHEN** VoiceOver die Kurve erreicht
- **THEN** liest es „Koffeinverlauf“ mit Titel, Höchstwert, Endwert und Toleranz und bietet Anpassen, das den Ausschnitt um eine Länge verschiebt; an einer Grenze fehlt die jeweilige Richtung

#### Scenario: Lesefehler
- **GIVEN** ein Block im Ausschnitt lässt sich nicht lesen
- **WHEN** der Ausschnitt angezeigt wird
- **THEN** steht dort „Koffeinverlauf konnte nicht geladen werden.“ mit „Erneut versuchen“, das genau diese Blöcke erneut lädt

### Requirement: Gespeicherte Lebensmittel

Das System SHALL je Nutzer gespeicherte Lebensmittel führen: eigene (`Own`) und gemerkte aus BLS oder Open Food Facts. App und Server MUST Werte je 100 g und Portionen auf 0,01 runden und gleich prüfen: Name 1–200 und Marke bis 160 Zeichen, kcal je 100 g Pflicht bis 950, je Makro bis 100 g und zusammen bis 105 g, bis 10 Portionen und 5 Barcodes. Ein Barcode MUST unter aktiven Lebensmitteln eindeutig sein (`saved_food_barcode_taken`), höchstens 1.000 sind aktiv (`saved_food_limit_reached`).

#### Scenario: Pflichtfelder und fehlende Makros
- **GIVEN** ein neues Lebensmittel ohne Namen oder ohne kcal je 100 g
- **WHEN** App oder Server es prüfen
- **THEN** melden beide denselben Feldfehler, und ein Lebensmittel mit Name und kcal ohne Makros wird ohne Makros gespeichert, nicht mit 0

#### Scenario: Gerundete Werte
- **GIVEN** Open Food Facts liefert für „Skyr“ 3,575 g Eiweiß je 100 g, und der Nutzer merkt es sich
- **WHEN** er später nur die Kategorie ändert
- **THEN** stehen in App und Server 3,58 g Eiweiß, und die Quelle gilt nicht als von ihm geändert

#### Scenario: Barcode schon vergeben
- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 aktiv und ein archiviertes „Quark“ mit demselben Barcode
- **WHEN** er „Skyr Natur“ mit diesem Barcode speichert oder „Quark“ wiederherstellt
- **THEN** lehnt das System beides mit `saved_food_barcode_taken` und dem Namen „Skyr“ ab
- **AND** nach dem Archivieren von „Skyr“ gelingt das Wiederherstellen von „Quark“

#### Scenario: Grenze von 1.000
- **GIVEN** Nutzer A hat 1.000 aktive und ein archiviertes gespeichertes Lebensmittel
- **WHEN** er ein weiteres anlegt oder das archivierte wiederherstellt
- **THEN** lehnt das System beides mit `saved_food_limit_reached` ab, und nach dem Archivieren eines anderen gelingt es

#### Scenario: Geänderte Katalogwerte
- **GIVEN** ein gemerktes BLS-Lebensmittel mit `valuesEditedByUser` false
- **WHEN** der Nutzer nur Kategorie oder Portionen ändert und danach die kcal
- **THEN** bleibt der Merker nach der ersten Speicherung false und ist nach der zweiten dauerhaft true

### Requirement: Standardmenge gespeicherter Lebensmittel

App und Server MUST die Standardmenge gleich bestimmen: Gramm und Stückzahl des zuletzt erfassten eigenen Eintrags in der Reihenfolge von „Zuletzt verwendet“, dessen Quell-Barcode einer der Barcodes ist, bei Lebensmitteln ohne Barcode mit gleichem Namen und gleicher Marke (getrimmt, ohne Groß-/Kleinschreibung). Ohne Treffer gilt die erste Portion mit Stückzahl 1, ohne Portion 100 g.

#### Scenario: Letzter Eintrag mit Barcode
- **GIVEN** „Skyr“ mit Barcode 4001234567890 wurde vorgestern mit 250 g und gestern mit 150 g erfasst
- **WHEN** App oder Server die Standardmenge bestimmen
- **THEN** ist sie 150 g

#### Scenario: Ohne passenden Eintrag
- **GIVEN** ein gespeichertes Lebensmittel ohne passenden Eintrag mit den Portionen „1 Becher“ 150 g und „1 Löffel“ 15 g
- **WHEN** die Standardmenge bestimmt wird
- **THEN** ist sie 150 g mit Stückzahl 1, und ohne Portionen 100 g

### Requirement: Snapshot aus gespeichertem Lebensmittel

Ein Eintrag oder Gericht-Bestandteil aus einem gespeicherten Lebensmittel MUST ein Snapshot ohne Referenz sein: Name, Marke und Werte je 100 g übernommen, Basis 100 g, Quelle „Eigenes Lebensmittel“ bei `Own`, sonst die gespeicherte Quelle und bei geänderten Werten mit „ (von dir geändert)“, Barcode gescannt, sonst der erste. Spätere Änderung oder Archivierung MUST vorhandene Snapshots unverändert lassen.

#### Scenario: Geändertes Open-Food-Facts-Lebensmittel erfassen
- **GIVEN** ein gemerktes Open-Food-Facts-Lebensmittel mit geänderten Werten und den Barcodes 4001234567890 und 4001234567891
- **WHEN** der Nutzer es ohne Scan erfasst
- **THEN** trägt der Eintrag die Quelle „Open Food Facts (von dir geändert)“, Barcode 4001234567890 und die Abrufzeit des Merkens

#### Scenario: Snapshot bleibt
- **GIVEN** ein Eintrag aus dem eigenen Lebensmittel „Protein-Shake“ mit 120 kcal je 100 g
- **WHEN** der Nutzer das Lebensmittel auf 130 kcal ändert und archiviert
- **THEN** zeigt der Eintrag weiter 120 kcal je 100 g

### Requirement: Bibliothek

Die Planungsseite SHALL „Bibliothek“ heißen und über den Menüpunkt „Bibliothek“ öffnen. Sie MUST zuerst den Abschnitt „Lebensmittel“ mit „Neues Lebensmittel anlegen“, „Gespeicherte Lebensmittel“ und „Archiviert“ zeigen, danach Gerichte, Tagesvorlagen und Ziele. „Gespeicherte Lebensmittel“ öffnet die Liste; ein Tipp auf eine Zeile öffnet dort „Lebensmittel bearbeiten“. „Archiviert“ listet archivierte; Wiederherstellen geht per Wischen oder Kontext-Sheet, ohne Inline-Textknöpfe.

#### Scenario: Abschnitte der Bibliothek
- **GIVEN** der Nutzer öffnet im Menü der Ernährung „Bibliothek“
- **WHEN** die Seite erscheint
- **THEN** heißt sie „Bibliothek“, und der erste Abschnitt „Lebensmittel“ steht vor „Gerichte“, „Tagesvorlagen“ und „Ziele“

#### Scenario: Aus dem Archiv wiederherstellen
- **GIVEN** „Skyr natur“ ist archiviert
- **WHEN** der Nutzer unter „Archiviert“ nach links wischt und „Wiederherstellen“ wählt
- **THEN** ist „Skyr natur“ wieder aktiv und steht in „Gespeicherte Lebensmittel“

#### Scenario: Wiederherstellen mit vergebenem Barcode
- **GIVEN** der Barcode des archivierten Lebensmittels gehört inzwischen einem aktiven
- **WHEN** der Nutzer es wiederherstellt
- **THEN** bleibt es archiviert, und die Meldung nennt das andere Lebensmittel

### Requirement: Gespeicherte Lebensmittel auswählen

Die Seite „Gespeicherte Lebensmittel“ SHALL ohne Suche je nicht leerer Kategorie einen Abschnitt in Vertragsreihenfolge zeigen, innen alphabetisch; jede Zeile zeigt Name (bei eigenen „Eigenes“), „Marke · Standardmenge · kcal“ und „+“ (44 × 44 pt). „In Gespeichert suchen“ MUST lokal und tippfehlertolerant über Name und Marke suchen, auch offline, und zeigt eine flache Liste. „+“ SHALL wie „+“ in „Zuletzt verwendet“ eintragen; ein Tipp auf die Zeile öffnet den Mengenschritt.

#### Scenario: Gruppiert nach Kategorie
- **GIVEN** gespeichert sind „Skyr natur“ (Milchprodukte & Eier), „Apfel“ und „Banane“ (Obst & Gemüse)
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** steht der Abschnitt „Obst & Gemüse“ mit „Apfel“ vor „Banane“ über „Milchprodukte & Eier“

#### Scenario: Plus mit Rückgängig
- **GIVEN** „Skyr natur“ hat die Standardmenge 150 g, und das Sheet gilt den Snacks
- **WHEN** der Nutzer auf „+“ neben „Skyr natur“ tippt
- **THEN** steht ein Eintrag mit 150 g in den Snacks, und oben steht „Skyr natur · 150 g zu den Snacks hinzugefügt.“ mit „Rückgängig“

#### Scenario: Tippfehler offline
- **GIVEN** der Nutzer ist offline, und „Skyr natur“ ist gespeichert
- **WHEN** er „skir“ in „In Gespeichert suchen“ eingibt
- **THEN** zeigt die flache Liste „Skyr natur“

#### Scenario: Noch nichts gespeichert
- **GIVEN** der Nutzer hat kein aktives gespeichertes Lebensmittel
- **WHEN** er „Gespeicherte Lebensmittel“ öffnet
- **THEN** steht dort „Noch nichts gespeichert“ mit Hinweis und „Eigenes Lebensmittel anlegen“

#### Scenario: Keine Treffer
- **GIVEN** kein gespeichertes Lebensmittel passt zu „Quark“
- **WHEN** der Nutzer „Quark“ sucht
- **THEN** steht dort „Keine Treffer in deinen gespeicherten Lebensmitteln“ mit „In allen Lebensmitteln suchen“, das die Suche mit „Quark“ öffnet, und „Eigenes Lebensmittel anlegen“

### Requirement: Gespeicherte Lebensmittel entfernen und pflegen

Wischen nach links SHALL „Entfernen“ zeigen und vor dem Archivieren „„<Name>“ aus Gespeichert entfernen?“ mit „Einträge und Gerichte bleiben unverändert.“, „Entfernen“ (rot) und „Abbrechen“ fragen. Langes Drücken MUST ein Kontext-Sheet mit dem Namen als Titel, „Bearbeiten“, „Kategorie ändern“ und „Entfernen“ (rot) öffnen. Beides MUST als benannte VoiceOver-Aktion erreichbar sein. Vorhandene Einträge und Gericht-Bestandteile MUST unverändert bleiben.

#### Scenario: Entfernen bestätigen
- **GIVEN** „Skyr natur“ ist gespeichert und steht in zwei Einträgen
- **WHEN** der Nutzer nach links wischt und „Entfernen“ bestätigt
- **THEN** ist „Skyr natur“ archiviert, nicht mehr in der Liste, und beide Einträge sind unverändert

#### Scenario: Entfernen abbrechen
- **GIVEN** die Rückfrage „„Skyr natur“ aus Gespeichert entfernen?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** bleibt „Skyr natur“ aktiv in der Liste

#### Scenario: Kategorie ändern
- **GIVEN** „Proteinriegel“ steht unter „Sonstiges“
- **WHEN** der Nutzer lange drückt, „Kategorie ändern“ und „Snacks & Süßes“ wählt
- **THEN** steht „Proteinriegel“ im Abschnitt „Snacks & Süßes“

### Requirement: Lesezeichen im Mengenschritt

Der Mengenschritt SHALL für Treffer aus BLS, Open Food Facts, „Zuletzt verwendet“ und gespeicherte ein Lesezeichen (44 × 44 pt) im Kopf zeigen, gefüllt bei passendem aktiven gespeicherten Lebensmittel. Setzen MUST es mit angezeigten Werten, Herkunft, BLS-Code bzw. Barcode und zugeordneter Kategorie anlegen und „In „Gespeichert“ unter <Kategorie>“ mit „Ändern“ bestätigen; erneutes Tippen archiviert („Nicht mehr gespeichert“, „Rückgängig“). Ungültige Katalogwerte öffnen das Formular mit Fehlern.

#### Scenario: BLS-Treffer merken
- **GIVEN** der Mengenschritt zeigt den BLS-Treffer „Apfel, roh“ mit Code `F110100`
- **WHEN** der Nutzer das Lesezeichen tippt
- **THEN** ist „Apfel, roh“ mit Herkunft BLS, Code `F110100` und Kategorie „Obst & Gemüse“ gespeichert, das Lesezeichen ist gefüllt, und oben steht „In „Gespeichert“ unter Obst & Gemüse“ mit „Ändern“

#### Scenario: Kategorie über Ändern
- **GIVEN** die Bestätigung „In „Gespeichert“ unter Sonstiges“ ist sichtbar
- **WHEN** der Nutzer „Ändern“ tippt und „Snacks & Süßes“ wählt
- **THEN** steht das Lebensmittel unter „Snacks & Süßes“

#### Scenario: Lesezeichen entfernen
- **GIVEN** das Lesezeichen ist gefüllt
- **WHEN** der Nutzer es erneut tippt
- **THEN** ist das Lebensmittel archiviert, ohne Dialog, und oben steht „Nicht mehr gespeichert“ mit „Rückgängig“

#### Scenario: Unplausible Katalogwerte
- **GIVEN** ein Open-Food-Facts-Treffer hat 1.200 kcal je 100 g
- **WHEN** der Nutzer das Lesezeichen tippt
- **THEN** öffnet das Formular mit diesen Werten und dem Fehler am Feld kcal, und ohne „Sichern“ entsteht nichts

#### Scenario: Zustand für VoiceOver
- **GIVEN** der Mengenschritt zeigt ein nicht gespeichertes Lebensmittel
- **WHEN** VoiceOver das Lesezeichen erreicht
- **THEN** liest es „Merken“, nach dem Setzen „Nicht mehr merken“

#### Scenario: Gemerkt aus Zuletzt verwendet
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist gemerkt und wurde gestern eingetragen
- **WHEN** der Nutzer „Apfel, roh“ unter „Zuletzt verwendet“ antippt
- **THEN** ist das Lesezeichen gefüllt, und erneutes Tippen archiviert das gemerkte Lebensmittel, statt es ein zweites Mal zu speichern

#### Scenario: Kein Treffer nur über den Namen
- **GIVEN** ein eigenes Lebensmittel „Haferflocken“ ohne Barcode ist gespeichert
- **WHEN** der Nutzer den BLS-Treffer „Haferflocken“ mit Code öffnet
- **THEN** ist das Lesezeichen leer

#### Scenario: Bearbeiten für VoiceOver
- **GIVEN** der Mengenschritt zeigt ein gespeichertes Lebensmittel
- **WHEN** der Nutzer am Lesezeichen die VoiceOver-Aktion „Bearbeiten“ wählt
- **THEN** öffnet „Lebensmittel bearbeiten“, und nach „Sichern“ zeigt der Mengenschritt die neuen Werte
- **AND** eingegebene Menge, Einheit und Uhrzeit bleiben; entfällt das Stückgewicht, steht eine Stückmenge in Gramm

### Requirement: Quelle eines gespeicherten Lebensmittels

Ein Eintrag aus einem gespeicherten Lebensmittel SHALL im Mengenschritt die Quellenzeile „Gespeichert · <Quelle>“ zeigen, bei eigenen „Eigenes Lebensmittel“, bei geänderten Katalogwerten mit „von dir geändert“. Der Eintrag entsteht als Snapshot; späteres Bearbeiten oder Entfernen MUST nur künftige Einträge betreffen.

#### Scenario: Geändertes Open-Food-Facts-Lebensmittel
- **GIVEN** der Nutzer hat bei „Skyr“ aus Open Food Facts die kcal geändert
- **WHEN** er es aus „Gespeicherte Lebensmittel“ antippt
- **THEN** zeigt der Mengenschritt „Gespeichert · Open Food Facts (von dir geändert)“

#### Scenario: Bearbeiten wirkt nur künftig
- **GIVEN** ein Eintrag „Skyr natur“ mit 63 kcal je 100 g
- **WHEN** der Nutzer das gespeicherte Lebensmittel auf 65 kcal je 100 g ändert
- **THEN** behält der Eintrag 63 kcal je 100 g, und ein neuer Eintrag hat 65 kcal je 100 g

### Requirement: BLS-Kategoriezuordnung

Beim Merken eines BLS-Lebensmittels SHALL die App die Kategorie über das Präfix des BLS-Codes wählen: F, G, K7, H6 → „Obst & Gemüse“; B, C, E4–E9, K1–K5 → „Brot, Getreide & Beilagen“; M, E1 → „Milchprodukte & Eier“; T, U, V, W → „Fleisch & Fisch“; H außer H6 → „Hülsenfrüchte, Nüsse & Tofu“; D, S → „Snacks & Süßes“; N, P → „Getränke“; alle übrigen → „Sonstiges“. Open Food Facts, eigene und ohne Code gemerkte Lebensmittel MUST mit „Sonstiges“ beginnen.

#### Scenario: Getreide statt Ei
- **GIVEN** BLS-Codes `E410000` und `E110000`
- **WHEN** die App sie zuordnet
- **THEN** ist `E410000` „Brot, Getreide & Beilagen“ und `E110000` „Milchprodukte & Eier“

#### Scenario: Ohne Code
- **GIVEN** ein BLS-Eintrag aus „Zuletzt verwendet“ ohne Code
- **WHEN** der Nutzer ihn merkt
- **THEN** beginnt die Kategorie mit „Sonstiges“

### Requirement: Eigenes Lebensmittel anlegen

Das Formular „Eigenes Lebensmittel“ bzw. „Lebensmittel bearbeiten“ SHALL „Abbrechen“ (Rückfrage nur bei Änderungen) und „Sichern“ zeigen sowie Name, Marke, Kategorie, „Nährwerte je 100 g“ mit „Etikett scannen“, „Portionen“ und „Barcodes“ mit „Barcode scannen“. „Sichern“ MUST erst bei gültigen Werten aktiv sein; Fehler stehen am Feld und nennen die Grenze. Fehlende Makros bleiben fehlend. Nach „Sichern“ folgt im Hinzufügen-Ablauf der Mengenschritt, in der Bibliothek die Liste.

#### Scenario: Pflichtfelder
- **GIVEN** das Formular ohne Name oder ohne kcal
- **WHEN** der Nutzer es ansieht
- **THEN** ist „Sichern“ deaktiviert

#### Scenario: Grenze am Feld
- **GIVEN** der Nutzer gibt 1.200 kcal je 100 g ein und verlässt das Feld
- **WHEN** das Feld den Fokus verliert
- **THEN** steht darunter „Höchstens 950 kcal je 100 g.“

#### Scenario: Doppelter Barcode
- **GIVEN** der Barcode 4012345678901 gehört schon zu „Skyr natur“
- **WHEN** der Nutzer ein anderes Lebensmittel mit diesem Barcode sichert
- **THEN** steht am Feld „Dieser Barcode gehört schon zu „Skyr natur““ mit „Anzeigen“

#### Scenario: Höchstzahl erreicht
- **GIVEN** der Nutzer hat 1.000 aktive gespeicherte Lebensmittel
- **WHEN** er ein neues sichert
- **THEN** steht am Formular „Du hast die Höchstzahl von 1.000 gespeicherten Lebensmitteln erreicht. Entferne eines, um ein neues anzulegen.“

#### Scenario: Offline
- **GIVEN** der Nutzer ist offline
- **WHEN** er das Formular öffnet
- **THEN** ist nur „Etikett scannen“ deaktiviert mit „Etikett scannen braucht eine Verbindung.“, und „Sichern“ speichert lokal

#### Scenario: Barcode scannen
- **GIVEN** das Formular ist offen, auch offline
- **WHEN** der Nutzer „Barcode scannen“ tippt und einen Barcode scannt
- **THEN** steht er im ersten leeren Barcode-Feld, sonst in einem neuen, und ein schon eingetragener Barcode kommt nicht doppelt dazu

#### Scenario: Unbekannter Barcode bis zum Eintrag
- **GIVEN** der Scan von 4012345678901 hat nichts gefunden
- **WHEN** der Nutzer „Als eigenes Lebensmittel anlegen“ wählt, Name und kcal eingibt und „Sichern“ tippt
- **THEN** öffnet der Mengenschritt, der Eintrag trägt Quelle „Eigenes Lebensmittel“ und den Barcode, und ein erneuter Scan findet das Lebensmittel

### Requirement: Gespeicherte Treffer in der Suche

Der Filter „Alle“ SHALL zuerst die Gruppe „Gespeichert“ mit bis zu 5 lokalen Treffern zeigen, auch offline, danach Katalog- und Online-Treffer. Katalog-Treffer mit gleichem BLS-Code bzw. Barcode wie ein dort angezeigter gespeicherter Treffer MUST nur in „Gespeichert“ erscheinen. In „Lebensmittel“ und „Marken“ SHALL ein gespeicherter Treffer ein gefülltes Lesezeichen tragen.

#### Scenario: Gespeichert zuerst
- **GIVEN** „Skyr natur“ ist gespeichert, und der BLS-Katalog kennt „Skyr“
- **WHEN** der Nutzer „skyr“ sucht
- **THEN** steht unter „Alle“ zuerst die Gruppe „Gespeichert“ mit „Skyr natur“, danach die Katalog-Treffer

#### Scenario: Keine Dublette
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist mit seinem Code gespeichert
- **WHEN** der Nutzer „apfel“ unter „Alle“ sucht
- **THEN** steht „Apfel, roh“ nur in „Gespeichert“

#### Scenario: Umbenanntes Lesezeichen
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist mit seinem Code als „Pink Lady“ gespeichert
- **WHEN** der Nutzer „apfel“ unter „Alle“ sucht
- **THEN** steht „Apfel, roh“ bei den Katalog-Treffern und trägt ein gefülltes Lesezeichen

#### Scenario: Markierung unter Lebensmittel
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist gespeichert
- **WHEN** der Nutzer „apfel“ unter „Lebensmittel“ sucht
- **THEN** trägt die Zeile „Apfel, roh“ ein gefülltes Lesezeichen

### Requirement: Bedienhilfen gespeicherter Lebensmittel

Liste, Mengenschritt und Formular gespeicherter Lebensmittel MUST bei Textgröße 1,3, 1,5 und 2,0 ohne abgeschnittene Kerninformation bleiben; „+“ und Lesezeichen bleiben erreichbar, Ziele sind mindestens 44 × 44 pt, und Zahlenfelder nutzen die Dezimaltastatur mit Komma, ohne dass die Tastatur das aktive Feld verdeckt. Das Lesezeichen eines gespeicherten bietet VoiceOver zusätzlich „Bearbeiten“.

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** sind Name und Standardmenge jeder Zeile vollständig lesbar, und „+“ bleibt tippbar
