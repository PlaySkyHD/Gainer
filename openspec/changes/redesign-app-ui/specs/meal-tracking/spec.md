## MODIFIED Requirements

### Requirement: Menge in Stück

Der Nutzer SHALL die Menge eines Lebensmittels mit bekanntem Stückgewicht als Anzahl eingeben können. Nach Auswahl eines Lebensmittels SHALL der Mengenschritt „Gramm | Stück“ anbieten, wenn ein Stückgewicht bekannt ist. Ein zuletzt verwendetes Lebensmittel beginnt mit der zuletzt eingetragenen Menge (in Stück nur, wenn sie zuletzt in Stück erfasst war); sonst beginnt der Schritt mit 1 Stück bzw. 100 g. Die App SHALL die Grammzahl als Anzahl × Stückgewicht berechnen und den Eintrag in der Liste mit der Anzahl anzeigen. Ein Stückgewicht SHALL aus Open Food Facts, der KI-Schätzung, der manuellen Eingabe oder einem früheren Eintrag stammen können. Im manuellen Formular SHALL „In Stück angeben“ Stückgewicht und Anzahl einblenden; ausgeschaltet entfällt nur die Anzahl.

#### Scenario: Vier Eier
- **GIVEN** „Ei, gekocht“ mit 50 g pro Stück in „Zuletzt verwendet“
- **WHEN** der Nutzer das Ei antippt, „Stück“ auf 4 stellt und „Hinzufügen“ tippt
- **THEN** entsteht ein Eintrag mit 200 g, und die Liste zeigt ihn mit 4 Stück und 310 kcal

#### Scenario: Manuell mit Stückgewicht
- **GIVEN** das manuelle Formular
- **WHEN** der Nutzer „In Stück angeben“ einschaltet, „Gewicht pro Stück“ 50 g und „Anzahl“ 4 eingibt
- **THEN** steht bei „Menge“ 200 g, und beim nächsten Mal kennt „Zuletzt verwendet“ das Stückgewicht

#### Scenario: Kein Stückgewicht bekannt
- **GIVEN** ein Lebensmittel ohne Stückgewicht
- **WHEN** der Nutzer es antippt
- **THEN** zeigt der Mengenschritt nur Gramm, und eine Anzahl lässt sich nicht wählen

### Requirement: Übernehmen schließt und setzt zurück

Tippt der Nutzer einen Treffer aus Zuletzt, Suche oder Barcode an, SHALL der Mengenschritt mit großer Zahl, Minus und Plus, den Kalorien und, falls bekannt, dem Protein für diese Menge und „Hinzufügen“ öffnen; erst „Hinzufügen“ speichert. Der erste Tipp auf die Zahl markiert sie ganz. Ohne gültige Menge MUST „Hinzufügen“ deaktiviert sein. Nach erfolgreichem Speichern eines Treffers, eines manuellen Eintrags oder von Salz SHALL das Sheet schließen. Schlägt das Speichern fehl, MUST das Sheet offen bleiben und den Fehler zeigen. Jedes Öffnen SHALL auf der Startseite mit leerer Suche, ohne alte Treffer und mit Quelle „Alle“ beginnen.

#### Scenario: Treffer übernehmen
- **GIVEN** die Suche zeigt „Hafer Flocken“
- **WHEN** der Nutzer den Treffer antippt und im Mengenschritt „Hinzufügen“ tippt
- **THEN** ist der Eintrag mit 100 g in der Mahlzeit gespeichert und das Sheet geschlossen

#### Scenario: Nächstes Öffnen
- **GIVEN** der Nutzer hat zuvor „Haferflocken“ gesucht und übernommen
- **WHEN** er das Sheet erneut öffnet und ins Suchfeld tippt
- **THEN** ist das Suchfeld leer und es stehen keine Treffer da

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

Langes Drücken auf „Hinzufügen“ einer Mahlzeit oder auf das Plus der Ernährung SHALL „Mehrere hinzufügen“ anbieten. Die Startseite des Hinzufügen-Sheets SHALL zusätzlich einen Schalter „Mehrere hinzufügen“ zeigen, der sich wieder ausschalten lässt, und VoiceOver SHALL die Aktion an „Hinzufügen“ einer Mahlzeit finden. In diesem Modus SHALL das Sheet nach jedem erfolgreichen Eintrag offen bleiben, zur Seite zurückkehren, von der das Lebensmittel kam, die Suche leeren und den Eintrag bestätigen. „Fertig“ im Kopf SHALL das Sheet schließen.

#### Scenario: Zwei Lebensmittel zum Mittagessen
- **GIVEN** der Nutzer drückt lange auf „Hinzufügen“ beim Mittagessen und wählt „Mehrere hinzufügen“
- **WHEN** er nacheinander „Hafer Flocken“ und „Banane roh“ über die Suche übernimmt
- **THEN** enthält das Mittagessen beide Einträge, das Sheet ist noch offen und das Suchfeld leer

#### Scenario: Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ offen
- **WHEN** der Nutzer „Fertig“ antippt
- **THEN** schließt das Sheet

#### Scenario: Ohne langes Drücken
- **GIVEN** das Hinzufügen-Sheet zeigt die Startseite
- **WHEN** der Nutzer den Schalter „Mehrere hinzufügen“ einschaltet
- **THEN** ist das Sheet im Modus „Mehrere hinzufügen“ mit „Fertig“ im Kopf

### Requirement: Gegliederte Startseite

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld, dann eine Reihe gleich breiter Schnellaktionen „Barcode“, „Schätzen“, „Etikett“ und „Manuell“, dann „Zuletzt verwendet“ mit bis zu fünf Lebensmitteln (auch manuell erfasste, die der gewählten Mahlzeit zuerst, jeweils mit der zuletzt eingetragenen Menge und ihren Kalorien) und „Alle anzeigen“ bei mehr, zuletzt ruhige Zeilen für „Gespeicherte Gerichte“ und „Salz“. Ohne Verbindung erklärt eine Zeile unter den Schnellaktionen, welche Wege fehlen. Eine Unterseite SHALL oben beginnen, auch wenn die Startseite gescrollt war.

#### Scenario: Reihenfolge
- **GIVEN** das Sheet „Hinzufügen“ ist offen
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** steht das Suchfeld über den Schnellaktionen, „Zuletzt verwendet“ zeigt die letzten Lebensmittel direkt, und „Salz“ steht zuletzt

## ADDED Requirements

### Requirement: Direkte Aktionen bei Gerichten und Vorlagen

Gespeicherte Gerichte SHALL im Hinzufügen-Sheet je einen Knopf „Bearbeiten“ und die Zeile „Neues Gericht anlegen“ zeigen. „Gerichte und Vorlagen“ SHALL die Zeile „Heute als Vorlage speichern“ (an anderen Tagen mit Datum) anbieten, ohne Einträge deaktiviert mit Grund. Anleitungstexte, die auf das Menü „…“ verweisen, MUST entfallen. Das Menü „…“ im Tab „Essen“ ist ein Pull-down am Knopf.

#### Scenario: Gericht bearbeiten
- **GIVEN** das gespeicherte Gericht „Overnight Oats“
- **WHEN** der Nutzer im Hinzufügen-Sheet „Gespeicherte Gerichte“ öffnet und bei „Overnight Oats“ „Bearbeiten“ tippt
- **THEN** öffnet der Editor des Gerichts, ohne Umweg über das Menü „…“

### Requirement: Mengenschritt nennt das Ziel

Der Mengenschritt SHALL im Knopf die Mahlzeit nennen („Zum Frühstück hinzufügen“, „Zu den Snacks hinzufügen“) und nur so hoch sein wie sein Inhalt. Die Kalorien für die gewählte Menge stehen über dem Knopf.

#### Scenario: Mittagessen
- **GIVEN** das Hinzufügen-Sheet für das Mittagessen
- **WHEN** der Nutzer „Hafer Flocken“ antippt
- **THEN** heißt der Knopf „Zum Mittagessen hinzufügen“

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

Die Kachel „Barcode“ SHALL sofort die Kamera öffnen. Ein Treffer führt direkt in den Mengenschritt; ohne Treffer oder bei einem Fehler bleiben „Erneut scannen“ und „Manuell erfassen“; Abbrechen führt zur Startseite zurück.

#### Scenario: Produkt nicht gefunden
- **GIVEN** der gescannte Barcode ist unbekannt
- **WHEN** der Scan endet
- **THEN** bietet die Seite „Erneut scannen“ und „Manuell erfassen“ an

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
