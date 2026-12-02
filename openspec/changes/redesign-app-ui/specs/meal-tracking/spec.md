## MODIFIED Requirements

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

### Requirement: Übernehmen schließt und setzt zurück

Ein Treffer aus Suche, Barcode oder „Zuletzt verwendet“ SHALL den Mengenschritt öffnen; erst dort speichert „Hinzufügen“. Nach erfolgreichem Speichern eines Treffers, eines manuellen Eintrags, von Salz oder über „+“ in „Zuletzt verwendet“ SHALL das Sheet schließen, außer „Mehrere hinzufügen“ ist an. Schlägt das Speichern fehl, MUST das Sheet offen bleiben und den Fehler zeigen. Jedes Öffnen SHALL auf der Startseite mit leerer Suche, ohne alte Treffer und mit Quelle „Alle“ beginnen.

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

Langes Drücken auf „Hinzufügen“ einer Mahlzeit oder auf das Plus der Ernährung SHALL „Mehrere hinzufügen“ anbieten; VoiceOver SHALL die Aktion an „Hinzufügen“ einer Mahlzeit finden. Ein Schalter „Mehrere hinzufügen“ am Ende der Startseite SHALL den Modus ein- und ausschalten. In diesem Modus SHALL das Sheet nach jedem erfolgreichen Eintrag offen bleiben, zur Seite zurückkehren, von der das Lebensmittel kam, die Suche leeren und den Eintrag bestätigen. „Fertig“ im Kopf SHALL das Sheet schließen.

#### Scenario: Zwei Lebensmittel zum Mittagessen
- **GIVEN** der Nutzer drückt lange auf „Hinzufügen“ beim Mittagessen und wählt „Mehrere hinzufügen“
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

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld „Lebensmittel oder Marke“ mit einem Barcode-Knopf rechts, dann gleich breite Schnellaktionen „Barcode“, „KI-Schätzung“, „Etikett scannen“ und „Manuell“. Direkt danach folgt „Zuletzt verwendet“, dann ruhige Zeilen für „Gespeicherte Gerichte“ und „Salz“ und zuletzt der Schalter „Mehrere hinzufügen“. Eine Unterseite SHALL oben beginnen, auch wenn die Startseite gescrollt war.

#### Scenario: Reihenfolge
- **GIVEN** das Sheet „Hinzufügen“ ist offen und es gibt zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** steht das Suchfeld über den Schnellaktionen, „Zuletzt verwendet“ folgt direkt darauf, „Salz“ steht nach den Zuletzt-Einträgen, und der Schalter „Mehrere hinzufügen“ steht zuletzt

#### Scenario: Ausblenden unter dem Kopf
- **GIVEN** die Startseite ist länger als das Sheet
- **WHEN** der Nutzer nach unten scrollt
- **THEN** blendet der Inhalt, der unter Kopf und Mahlzeit-Auswahl gleitet, am oberen Rand aus

### Requirement: Online-Wege nur mit Anbindung

Ohne Online-Anbindung MUST das Hinzufügen-Sheet die Schnellaktionen „Barcode“, „KI-Schätzung“ und „Etikett scannen“ sowie den Barcode-Knopf im Suchfeld gesperrt zeigen, damit kein Scan und kein Foto erst danach scheitert. Eine Zeile unter den Schnellaktionen SHALL nennen, welche Wege fehlen („Barcode, KI-Schätzung und Etikett scannen: Nur mit Verbindung.“). Die Suche bleibt verfügbar.

#### Scenario: Ohne Anbindung
- **GIVEN** der Nutzer ist ohne Online-Anbindung angemeldet
- **WHEN** er das Hinzufügen-Sheet für eine Mahlzeit öffnet
- **THEN** sind „Barcode“, „KI-Schätzung“ und „Etikett scannen“ blass und nicht tippbar, darunter steht „Barcode, KI-Schätzung und Etikett scannen: Nur mit Verbindung.“, und das Suchfeld bleibt verfügbar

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

## ADDED Requirements

### Requirement: Direkte Aktionen bei Gerichten und Vorlagen

Gespeicherte Gerichte SHALL im Hinzufügen-Sheet je einen Knopf „Bearbeiten“ und die Zeile „Neues Gericht anlegen“ zeigen. „Gerichte und Vorlagen“ SHALL die Zeile „Heute als Vorlage speichern“ (an anderen Tagen mit Datum) anbieten, ohne Einträge deaktiviert mit Grund. Anleitungstexte, die auf das Menü „…“ verweisen, MUST entfallen. Das Menü „…“ im Tab „Essen“ ist ein Pull-down am Knopf.

#### Scenario: Gericht bearbeiten
- **GIVEN** das gespeicherte Gericht „Overnight Oats“
- **WHEN** der Nutzer im Hinzufügen-Sheet „Gespeicherte Gerichte“ öffnet und bei „Overnight Oats“ „Bearbeiten“ tippt
- **THEN** öffnet der Editor des Gerichts, ohne Umweg über das Menü „…“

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

Die Kachel „Barcode“ und der Barcode-Knopf rechts im Suchfeld der Startseite SHALL sofort die Kamera öffnen. Ohne Online-Anbindung oder während einer Online-Aktion MUST beide gesperrt sein. Ein Treffer führt direkt in den Mengenschritt; ohne Treffer oder bei einem Fehler bleiben „Erneut scannen“ und „Manuell erfassen“; Abbrechen führt zur Startseite zurück.

#### Scenario: Produkt nicht gefunden
- **GIVEN** der gescannte Barcode ist unbekannt
- **WHEN** der Scan endet
- **THEN** bietet die Seite „Erneut scannen“ und „Manuell erfassen“ an

#### Scenario: Barcode-Knopf im Suchfeld
- **GIVEN** die Startseite des Hinzufügen-Sheets mit Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf rechts im Suchfeld tippt
- **THEN** öffnet sich sofort die Kamera wie bei der Kachel „Barcode“

#### Scenario: Barcode-Knopf ohne Verbindung
- **GIVEN** die Startseite des Hinzufügen-Sheets ohne Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf im Suchfeld ansieht
- **THEN** ist er wie die Kachel „Barcode“ gesperrt, und VoiceOver nennt ihn „Barcode scannen“, nicht aktivierbar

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

Im Modus „Mehrere hinzufügen“ SHALL „Fertig“ als Signal-Kopftaste im Kopf der Seiten ohne eigene Hauptaktion stehen (Startseite, Zuletzt verwendet, Suche, Gespeicherte Gerichte). Seiten mit eigener gefüllter Hauptaktion (Menge, Manuell, Salz, Etikett, Schätzen, Barcode) MUST kein „Fertig“ zeigen.

#### Scenario: Manuell ohne Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ auf der Startseite offen
- **WHEN** der Nutzer „Manuell“ öffnet
- **THEN** zeigt der Kopf kein „Fertig“, und „Hinzufügen“ ist die einzige gefüllte Aktion

#### Scenario: Zurück zur Startseite
- **GIVEN** das Sheet zeigt im Modus „Mehrere hinzufügen“ die Seite „Manuell“
- **WHEN** der Nutzer „Zurück“ tippt
- **THEN** steht „Fertig“ wieder im Kopf und schließt bei einem Tipp das Sheet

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
