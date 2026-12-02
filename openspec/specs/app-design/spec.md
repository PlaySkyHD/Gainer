# app-design Specification

## Purpose
Einheitliches visuelles System und gemeinsame Bedienmuster der iPhone-App: Farbrollen in Hell und Dunkel, Karten, Typografie, Tableiste, Toolbar, Sheets, Dialoge, Gesten und Barrierefreiheit.

## Requirements

### Requirement: Hell- und Dunkelmodus nach Systemeinstellung

Die App MUST ein helles und ein dunkles Erscheinungsbild besitzen und standardmäßig der iOS-Einstellung folgen. Unter „Mehr › Darstellung“ SHALL der Nutzer „Automatisch“, „Hell“ oder „Dunkel“ wählen; Hell und Dunkel gelten auch für Tastatur, Teilen-Sheet und Systemdialoge. Die Wahl bleibt nur auf dem Gerät und gilt ab dem ersten Bild nach dem Start. Ein Wechsel der Systemeinstellung oder der Wahl SHALL ohne Neustart und ohne Verlust eingegebener Werte übernommen werden.

#### Scenario: Systemwechsel während der Eingabe
- **GIVEN** der Nutzer tippt im hellen Modus ein Gewicht in eine Satzzeile
- **WHEN** iOS auf den Dunkelmodus wechselt
- **THEN** stellt die App sofort dunkel dar, das Feld bleibt fokussiert und der eingegebene Wert bleibt erhalten

#### Scenario: Dunkel erzwingen
- **GIVEN** iOS steht auf Hell
- **WHEN** der Nutzer unter „Mehr › Darstellung“ „Dunkel“ tippt
- **THEN** stellt die App ohne Sichern und ohne Neustart dunkel dar, die Seite bleibt offen, und Tastatur, Teilen-Sheet und Systemdialoge erscheinen ebenfalls dunkel

#### Scenario: Wahl bleibt nach Neustart und Abmelden
- **GIVEN** der Nutzer hat „Hell“ gewählt und iOS steht auf Dunkel
- **WHEN** er sich abmeldet oder die App neu startet
- **THEN** zeigen Anmeldung und App ab dem ersten Bild hell; die Wahl liegt nur auf dem Gerät und wird nicht synchronisiert

### Requirement: Farbrollen

Die App SHALL Farben ausschließlich über benannte Rollen verwenden: Seite, Panel, Feld, Kante, Trenner, Spur, Steuerkontur, Primär-, Sekundär- und Platzhaltertext, Akzent (Textfarbe für Aktionen und Umkehrung), Signal (die Farbe der Farbwelt, nur als Fläche) mit Signal-Inhalt, Warnung und Destruktiv. Die Neutralen sind warmes Graphit: Dunkel ist die Seite fast schwarz, hell Papier. Panels liegen kaum heller als die Seite und werden durch eine feine Kante abgegrenzt.

#### Scenario: Dunkelmodus-Grundfarben
- **GIVEN** der Dunkelmodus ist aktiv
- **WHEN** ein beliebiger Hauptbereich angezeigt wird
- **THEN** ist die Seite fast schwarz und warm, Panels tragen eine feine Kante, höchstens eine Taste ist mit der Signalfarbe gefüllt und destruktive Aktionen sind rot

#### Scenario: Keine fest codierten Farben
- **GIVEN** ein beliebiger Screen der App
- **WHEN** zwischen Hell- und Dunkelmodus gewechselt wird
- **THEN** wechseln alle Flächen-, Text- und Akzentfarben gemeinsam und es bleiben keine Elemente in der Farbe des anderen Modus stehen

### Requirement: Kontrast und Lesbarkeit

Primär- und Sekundärtext MUST in beiden Modi ein Kontrastverhältnis von mindestens 4,5:1 zu ihrer Fläche erreichen, Akzent auf Fläche mindestens 3:1. Platzhalter für Vorwerte MUST sich deutlich von eingetragenen Werten unterscheiden und dürfen den Zustand nicht allein über Farbe vermitteln.

#### Scenario: Vorwert und eingetragener Wert
- **GIVEN** eine Satzzeile mit einem eingetragenen Wert und einer mit Vorwert-Platzhalter
- **WHEN** VoiceOver beide Felder vorliest
- **THEN** wird der eingetragene Wert als Wert und der Platzhalter als „Vorwert“ angesagt

### Requirement: Flächen, Karten und Rundungen

Inhalte SHALL in Panels auf dem Hintergrund liegen: etwa 12 pt Rundung mit feiner Kante statt Schatten, auch mit nur einer Zeile; Sheets haben oben etwa 24 pt. Bedienelemente sind Tasten mit 8 bis 14 pt Rundung statt Pillen, Werkzeugtasten 44 × 44 pt statt Kreisen, Haken Quadrate. Zeilen einer Liste trennt ein feiner Trenner. Sheets und Dialoge MUST eine Ebene über der Seite liegen: Im Dunkelmodus sind ihre Fläche und ihre Zeilen heller als die Seite und die Zeilen heller als die Sheet-Fläche.

#### Scenario: Gruppierte Einstellungen
- **GIVEN** eine Liste zusammengehöriger Einstellungen
- **WHEN** sie angezeigt wird
- **THEN** stehen die Zeilen in einem gemeinsamen Panel mit feiner Kante und feinen Trennern, darüber optional ein Abschnittskopf als Kennung

#### Scenario: Langer Abschnittskopf
- **GIVEN** ein Abschnittskopf mit mehr als zwei Wörtern oder 20 Zeichen, etwa „Gespeicherte Gerichte“
- **WHEN** er angezeigt wird
- **THEN** steht er in normaler Schreibung in Geist statt als Kennung in Versalien

#### Scenario: Sheet im Dunkelmodus
- **GIVEN** der Dunkelmodus ist aktiv
- **WHEN** ein Formular-Sheet wie der Check-in geöffnet wird
- **THEN** ist die Sheet-Fläche dunkelgrau und ihre Zeilen sind heller als die Fläche, nicht dunkler

#### Scenario: Werkzeugtaste statt Kreis
- **GIVEN** der Kopf eines Sheets oder einer Seite mit „…“ oder „+“
- **WHEN** er angezeigt wird
- **THEN** ist die Aktion ein Quadrat von 44 × 44 pt mit 12 pt Rundung und kein Kreis

### Requirement: Typografie

Die App MUST Geist und Geist Mono mit Dynamic Type verwenden: große Seitentitel, die beim Scrollen in eine kompakte Titelleiste übergehen und bei großer Schrift an Wortgrenzen umbrechen statt zu schrumpfen, Panel- und Übungstitel, Eingabewerte und Feldlabels in Geist. Leitzahlen mit Einheit, Timer, Satzwerte und Kennungen SHALL in Geist Mono mit fester Zeichenbreite stehen; Leitzahlen ab 22 pt wachsen höchstens bis 1,3. Tastatur, Systemdialoge und Share-Sheet bleiben in der Systemschrift.

#### Scenario: Großer Titel beim Scrollen
- **GIVEN** das Tagebuch ist am Listenanfang mit großem Titel geöffnet
- **WHEN** der Nutzer nach unten scrollt
- **THEN** wechselt der Titel in eine kompakte Titelleiste und die Aktionen bleiben erreichbar

#### Scenario: Langer Titel bei großer Schrift
- **GIVEN** Textgröße 2 auf einem 320 pt breiten iPhone
- **WHEN** der Nutzer „Persönliche Daten“ öffnet
- **THEN** steht der große Titel zweizeilig, mindestens so groß wie bei normaler Textgröße, und kein Wort ist getrennt; beim Scrollen blendet er aus, statt angeschnitten unter den Kopftasten zu stehen

#### Scenario: Große Schrift
- **GIVEN** der Nutzer hat in iOS eine der größten Textgrößen aktiviert
- **WHEN** eine Satzzeile angezeigt wird
- **THEN** sind Gewicht, Wiederholungen und Satzlabel vollständig lesbar und nicht abgeschnitten

#### Scenario: Leitzahl bei großer Schrift
- **GIVEN** Textgröße 200 %
- **WHEN** die Übersicht „1.136 kcal übrig“ zeigt
- **THEN** ist die Zahl höchstens 1,3-mal so groß wie bei Standardgröße und das Wort „übrig“ daneben wächst voll mit

### Requirement: Schwebende Tableiste

Die Hauptnavigation SHALL eine schwebende, gerundete Leiste am unteren Rand mit dauerhaft beschrifteten Icons sein. Der aktive Tab MUST als Umkehrung markiert sein: Fläche in Textfarbe, Symbol und Beschriftung in der Gegenfarbe. Die Leiste enthält in dieser Reihenfolge die Bereiche Übersicht, Check-in, Essen, Training und Mehr.

#### Scenario: Tab wechseln
- **GIVEN** der Tab „Übersicht“ ist aktiv
- **WHEN** der Nutzer „Training“ antippt
- **THEN** wird der Trainingsbereich angezeigt und „Training“ ist als Umkehrung hervorgehoben

#### Scenario: Aktives Training minimiert
- **GIVEN** ein minimiertes aktives Training
- **WHEN** ein beliebiger Tab angezeigt wird
- **THEN** liegt die kompakte Trainingsleiste direkt über der Tableiste, ohne Inhalte oder Tabs zu verdecken

### Requirement: Toolbar-Aktionen

Seitenaktionen SHALL als Werkzeugtasten (44 × 44 pt, 12 pt Rundung, Feldfläche mit Symbol in Textfarbe) oder als Kopftasten oben links und rechts erscheinen (z. B. „Bearbeiten“, „+“, „…“). Die Abschlussaktion eines Formulars oder Sheets wie „Sichern“ MUST als Signal-Kopftaste dargestellt werden. „Beenden“ im Kopf eines Krafttrainings MUST eine ruhige, tonale Taste sein, weil die Signalfläche der Aktion des Moments gehört.

#### Scenario: Primäraktion im Training
- **GIVEN** ein aktives Training ist geöffnet
- **WHEN** die obere Leiste angezeigt wird
- **THEN** ist „Beenden“ eine tonale Taste ohne Signalfläche, und Minimieren, Timer und Menü sind Werkzeugtasten

#### Scenario: Sichern im Sheet
- **GIVEN** das Check-in-Sheet mit gültigem Gewicht
- **WHEN** der Nutzer den Kopf ansieht
- **THEN** ist „Sichern“ rechts eine Signal-Kopftaste

### Requirement: Sheets und Kontextmenüs

Kleine Menüs an einem Toolbar-Knopf („…“, „+“) SHALL als Pull-down direkt am Knopf erscheinen, destruktive Einträge rot am Ende. Umfangreichere Kontextaktionen SHALL in einem Bottom-Sheet mit Standard-Kopf erscheinen (Schließen links, Titel mittig): oben eine Reihe gleich breiter Icon-Text-Buttons für die häufigsten Aktionen, darunter gruppierte Karten. Destruktive Aktionen MUST rot als Zeile in einer eigenen Gruppe am Ende stehen, nie als Kachel.

#### Scenario: Übungsmenü
- **GIVEN** ein Übungsblock im Training
- **WHEN** der Nutzer dessen Menü öffnet
- **THEN** zeigt ein Sheet mit dem Übungsnamen oben die Reihe „Verschieben“ und „Ersetzen“, darunter Gruppen für Notiz, Verlauf, Graphen, Rekorde und Gewichtseinheit und am Ende „Löschen“ in Rot

#### Scenario: Pull-down am Plus
- **GIVEN** der Trainings-Tab
- **WHEN** der Nutzer „+“ tippt
- **THEN** öffnet direkt am Knopf ein Menü mit „Leeres Training starten“ und „Cardio starten“, ohne Sheet

#### Scenario: Sheet schließen
- **GIVEN** ein offenes Kontext-Sheet
- **WHEN** der Nutzer nach unten wischt oder X tippt
- **THEN** schließt das Sheet ohne Änderung und der Fokus kehrt zum auslösenden Element zurück

### Requirement: Bestätigungsdialoge

Entscheidungen mit mehreren Ausgängen SHALL als zentrierter, gerundeter Dialog mit Titel, kurzem Inhalt (Erklärung oder Liste) und vertikal gestapelten, vollbreiten Aktionen erscheinen. Destruktive Bestätigungen MUST rot beschriftet sein und dürfen nicht die vorausgewählte Aktion sein.

#### Scenario: Training löschen bestätigen
- **GIVEN** der Nutzer wählt „Löschen“ für ein Training
- **WHEN** der Bestätigungsdialog erscheint
- **THEN** ist „Löschen“ rot beschriftet, „Abbrechen“ ist verfügbar und ein versehentliches Bestätigen per Return-Taste ist nicht möglich

#### Scenario: Liste statt Erklärung
- **GIVEN** beim Beenden eines Trainings fehlen in zwei Übungen Werte
- **WHEN** der Fehlwerte-Dialog erscheint
- **THEN** stehen unter dem Titel nur die offenen Sätze je Übung, ohne erklärenden Absatz

### Requirement: Alle Bereiche im gemeinsamen Design

Alle Screens (Übersicht, Check-in, Essen, Mehr, Sync, Apple Health, Anmeldung, Kontoverwaltung) MUST die gemeinsamen Farbrollen, Panels, Tasten, Toolbar-Aktionen, Sheets und Dialoge verwenden.

#### Scenario: Ernährungstag im Dunkelmodus
- **GIVEN** der Ernährungstag eines Nutzers mit Einträgen
- **WHEN** er im Dunkelmodus angezeigt wird
- **THEN** stehen Mahlzeiten als Panels mit feiner Kante auf dem Graphit-Hintergrund und Aktionen sind Tasten oder tragen ein Aktionssymbol

### Requirement: Einheitlicher Screen-Aufbau

Jeder Tab-Screen SHALL wie der Trainings-Tab aufgebaut sein: großer Titel ohne Untertitel, Seitenaktionen in der Toolbar, Inhalte in Panels mit Kennung als Kopf und optionaler Fußnote. Signaltasten im Inhalt MUST auf die Abschlussaktion eines Formulars oder Sheets und auf die eine Aktion des Moments beschränkt sein, höchstens eine je Screen, etwa „Pause starten“ nach einem erfassten Satz oder „Check-in eintragen“, solange heute kein Check-in existiert.

#### Scenario: Check-in eintragen
- **GIVEN** der Check-in-Tab ist geöffnet und für heute gibt es schon einen Check-in
- **WHEN** der Nutzer einen weiteren Check-in anlegen will
- **THEN** findet er dafür eine Werkzeugtaste „+“ oben rechts und keine Signaltaste im Inhalt

#### Scenario: Kein Untertitel
- **GIVEN** einer der Tabs Übersicht, Check-in, Essen oder Mehr
- **WHEN** er angezeigt wird
- **THEN** folgt auf den großen Titel direkt der Inhalt ohne erklärenden Untertitel

#### Scenario: Aktion des Moments ohne heutigen Check-in
- **GIVEN** für heute gibt es noch keinen Check-in
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht in „Heute“ die Signaltaste „Check-in eintragen“, und „+“ bleibt oben rechts

### Requirement: Listenzeilen und Gesten

Listeneinträge SHALL per Antippen geöffnet, per Wischen nach links nach Bestätigung gelöscht und per langem Drücken mit einem Kontext-Sheet bedient werden. Inline-Textbuttons wie „Nach oben“, „Nach unten“ oder „Entfernen“ MUST NOT in Listenzeilen erscheinen. Löschen per Wischen und langes Drücken MUST auch mit VoiceOver als benannte Aktion erreichbar sein.

#### Scenario: Lebensmittel löschen
- **GIVEN** ein Lebensmitteleintrag in einer Mahlzeit
- **WHEN** der Nutzer ihn nach links wischt und „Löschen“ bestätigt
- **THEN** wird der Eintrag entfernt; bei „Abbrechen“ bleibt er unverändert

#### Scenario: Kontext-Sheet
- **GIVEN** ein Lebensmitteleintrag
- **WHEN** der Nutzer lange darauf drückt
- **THEN** öffnet ein Sheet mit dem Namen als Titel und den Aktionen des Eintrags, Löschen rot

#### Scenario: Reihenfolge ändern
- **GIVEN** eine Mahlzeit mit mehreren Einträgen
- **WHEN** der Nutzer „Verschieben“ wählt
- **THEN** öffnet ein Neuordnen-Sheet mit Ziehgriffen, das die neue Reihenfolge speichert

#### Scenario: Löschen mit VoiceOver
- **GIVEN** VoiceOver ist aktiv und ein Passkey steht in der Liste
- **WHEN** der Nutzer auf der Zeile die Aktion „Entfernen“ wählt und bestätigt
- **THEN** wird der Passkey entfernt wie beim Wischen

### Requirement: Sheets mit Griff

Alle Bottom-Sheets SHALL einen Griff oben zeigen und per Wischen nach unten, per X oder per Tippen auf den Hintergrund schließen. Ein kurzes Ziehen MUST zurückfedern. Der Kopf eines Sheets SHALL wie eine Navigationsleiste aufgebaut sein: Werkzeugtaste X links, Titel mittig und einzeilig, die Abschlussaktion wie „Sichern“ als Kopftaste rechts, alles auf dem 16-pt-Rand des Inhalts. Deaktiviert ist sie eine Feldfläche mit lesbarer Schrift. Sheets MUST unterhalb der Statusleiste enden.

#### Scenario: Sheet wegwischen
- **GIVEN** ein offenes Sheet außerhalb des Trainings
- **WHEN** der Nutzer es schnell nach unten wischt
- **THEN** schließt das Sheet ohne Änderung

#### Scenario: Langes Sheet
- **GIVEN** ein Sheet mit mehr Inhalt als Bildschirmhöhe, etwa der Kalorienrechner
- **WHEN** es geöffnet wird
- **THEN** liegen Griff und Werkzeugtaste X unterhalb von Uhrzeit und Akkuanzeige und der Inhalt scrollt im Sheet

### Requirement: Datumsauswahl

Datum und Uhrzeit SHALL über eine Zeile mit aktuellem Wert rechts gewählt werden. In einem Formular MUST die Auswahl direkt unter der Zeile aufklappen, ohne zweites Sheet; immer ist höchstens eine Auswahl offen. Ein Tag wird in einem Monatskalender gewählt, mit Schnellwahl wie „Heute“ und „Gestern“, wo sie passt, und Sprung zu Monat und Jahr über den Monatstitel. Drehräder und Freitext (JJJJ-MM-TT) MUST entfallen. Ohne Formular öffnet der Kalender im Sheet.

#### Scenario: Zeitraum für Apple Health
- **GIVEN** die Apple-Health-Prüfung
- **WHEN** der Nutzer „Von“ antippt
- **THEN** klappt unter der Zeile ein Monatskalender auf und der angetippte Tag erscheint in der Zeile

#### Scenario: Geburtsdatum
- **GIVEN** die Seite „Persönliche Daten“
- **WHEN** der Nutzer das Geburtsdatum antippt und auf den Monatstitel tippt
- **THEN** kann er erst das Jahr und dann den Monat wählen, ohne Monat für Monat zu blättern

### Requirement: Funktionen bleiben erreichbar

Jede Funktion eines Bereichs MUST über Antippen, Geste, Kontext-Sheet, Toolbar oder Bearbeiten-Modus erreichbar sein.

#### Scenario: Funktion ohne Inline-Button
- **GIVEN** eine Listenzeile ohne Inline-Buttons
- **WHEN** der Nutzer sie verschieben oder löschen will
- **THEN** findet er die Aktion im Kontext-Sheet per langem Drücken oder per Wischen

### Requirement: Druck-Feedback

Jedes tippbare Element MUST beim Aufsetzen des Fingers sichtbar reagieren, nicht erst beim Loslassen: Zeilen und Panels heben sich hervor, Tasten werden dunkler und rücken 1 pt nach unten, nichts skaliert. Gleitet der Finger weg oder beginnt ein Scrollen, MUST die Rückmeldung ohne Aktion verschwinden. Bei reduzierter Bewegung SHALL nur die Farbe wechseln.

#### Scenario: Zeile beim Drücken
- **GIVEN** eine tippbare Zeile in den Einstellungen
- **WHEN** der Nutzer den Finger auflegt und noch nicht loslässt
- **THEN** ist die Zeile hervorgehoben und die Hervorhebung blendet nach dem Loslassen aus

#### Scenario: Wegziehen bricht ab
- **GIVEN** der Nutzer drückt auf eine Zeile
- **WHEN** er den Finger wegzieht und loslässt
- **THEN** verschwindet die Hervorhebung und die Aktion wird nicht ausgelöst

#### Scenario: Kachel bei reduzierter Bewegung
- **GIVEN** in iOS ist „Bewegung reduzieren“ aktiv
- **WHEN** der Nutzer eine Kachel im Kontext-Sheet drückt
- **THEN** wechselt nur ihre Farbe, ohne Versatz und ohne kleiner zu werden

### Requirement: Bestätigung, Fehler und Haptik

Das Ergebnis einer Aktion SHALL kurz bestätigt werden (dunkle Bestätigung im Anzeigefenster oben, Haptik, VoiceOver-Ansage), Fehler MUST sichtbar und angesagt werden. Haptik SHALL nur für bedeutsame Momente erfolgen: Auswahl, Bestätigen, Löschen, Erfolg, Warnung und Fehler.

#### Scenario: Bestätigung einer Aktion
- **GIVEN** eine Aktion ist erfolgreich abgeschlossen
- **WHEN** der Screen sie bestätigt
- **THEN** erscheint oben kurz eine dunkle Bestätigung mit Haken-Quadrat und Text, in Hell und Dunkel gleich, das Gerät gibt eine leichte Haptik, VoiceOver sagt den Text an und die Bestätigung verschwindet nach etwa 1,6 Sekunden von selbst

#### Scenario: Fehler wird angesagt
- **GIVEN** VoiceOver ist aktiv
- **WHEN** eine Fehlermeldung erscheint
- **THEN** sagt VoiceOver sie sofort an und das Gerät gibt die Fehler-Haptik

### Requirement: Kopieren mit Bestätigung

Kopieren in die Zwischenablage MUST immer bestätigt werden: mit „Kopiert“ in der Zeile oder als kurze Bestätigung, mit leichter Haptik und VoiceOver-Ansage. Scheitert das Kopieren, MUST „Kopieren fehlgeschlagen“ erscheinen. Eine Kopierzeile SHALL nach zwei Sekunden in ihren Ruhezustand zurückkehren, ohne dass sich das Layout verschiebt.

#### Scenario: Einladungslink kopieren
- **GIVEN** der Betreiber hat einen Einladungslink erstellt
- **WHEN** er „Einladungslink kopieren“ antippt
- **THEN** liegt der Link in der Zwischenablage, die Zeile zeigt einen Haken und „Kopiert“, VoiceOver sagt „Kopiert“ an und nach zwei Sekunden zeigt die Zeile wieder das Kopiersymbol

#### Scenario: Kopieren scheitert
- **GIVEN** das System verweigert die Zwischenablage
- **WHEN** der Nutzer die MCP-Adresse antippt
- **THEN** zeigt die Zeile „Kopieren fehlgeschlagen“ statt „Kopiert“ und VoiceOver sagt den Fehler an

#### Scenario: Übergabedaten kopieren
- **GIVEN** der Nutzer bestätigt „Wechselcode kopieren“
- **WHEN** der Wechselcode in der Zwischenablage liegt
- **THEN** erscheint oben kurz „Kopiert“

### Requirement: Zustände von Listenzeilen

Eine Zeile, die im aktuellen Zustand nicht bedienbar ist, MUST blass erscheinen und für VoiceOver als deaktiviert gelten. Destruktive Zeilen wie „Abmelden“ SHALL rot sein, ausgewählte Zeilen in Auswahllisten zeigen einen Haken und gelten für VoiceOver als ausgewählt. Eine Zeile mit Schalter MUST für VoiceOver ein Element mit dem Titel sein.

#### Scenario: Deaktivierte Zeile
- **GIVEN** das Gerät ist offline
- **WHEN** die Zeile „Jetzt synchronisieren“ angezeigt wird
- **THEN** ist sie blass, reagiert nicht auf Antippen und VoiceOver nennt sie gedimmt

#### Scenario: Schalter mit Titel
- **GIVEN** VoiceOver ist aktiv
- **WHEN** der Nutzer eine Zeile „Erinnerungen“ mit Schalter fokussiert
- **THEN** sagt VoiceOver Titel und Schalterzustand als ein Element an

### Requirement: Dialoge mit Rollen

Ein Bestätigungsdialog SHALL wie ein iOS-Alert höchstens eine Standardaktion (gefüllt), destruktive Aktionen in Rot und „Abbrechen“ bzw. „Weitertrainieren“ als ruhigen Text ohne Fläche zeigen. Bei großer Schrift scrollt nur der Text, die Aktionen bleiben stehen. Eine Knopfbeschriftung MUST nur an Leerzeichen umbrechen; passt ihr längstes Wort nicht in die Breite, wird die Beschriftung verkleinert.

#### Scenario: Langes Wort bei großer Schrift
- **GIVEN** Textgröße 200 % und ein Dialog mit „Weitertrainieren“
- **WHEN** der Dialog erscheint
- **THEN** steht „Weitertrainieren“ in einer Zeile

### Requirement: Symbole wachsen mit der Schrift

Symbole im Inhalt (Zeilensymbole, Pfeile, Haken, Symbole in Tasten und Minus/Plus) SHALL wie SF Symbols mit der Textgröße wachsen, höchstens um den Faktor 1,75; Leisten und Tableiste bleiben fest. Eine deaktivierte Hauptaktion steht als Feldfläche ohne Signal mit lesbarer, gedämpfter Schrift.

#### Scenario: Große Schrift in „Mehr“
- **GIVEN** Textgröße 200 %
- **WHEN** der Nutzer „Mehr“ öffnet
- **THEN** sind Zeilensymbole und Pfeile größer als bei Standardgröße und stehen neben ihrem Text

#### Scenario: Deaktivierter Hauptknopf im Dunkelmodus
- **GIVEN** Dunkelmodus und „Gerätewechsel bestätigen“ ist noch nicht möglich
- **WHEN** der Nutzer „Sync & Gerät“ öffnet
- **THEN** ist die Beschriftung lesbar und die Taste als Feldfläche ohne Signal erkennbar deaktiviert

### Requirement: Farbkontrast nach WCAG

Alle Textrollen SHALL auf Seite, Panel und Feld bzw. Taste in Hell und Dunkel mindestens 4,5:1 erreichen (WCAG 2.2 AA); Warnung, Rot, Statusfarben und Platzhalter mit Hinweisen gelten als Text, die Signalfarbe ist nie Text. Zeiger, Steuerkonturen und Symbole erreichen gegenüber Fläche bzw. Spur mindestens 3:1, mit „Kontrast erhöhen“ auch Kanten. Warnung und Rot MUST sich im Farbton und im Symbol (Dreieck bzw. Achteck) unterscheiden. Nur Deaktiviertes darf blasser sein.

#### Scenario: Verweis im Hellmodus
- **GIVEN** Hellmodus
- **WHEN** „Alle anzeigen ›“ in Textfarbe mit Chevron auf dem Seitenhintergrund steht
- **THEN** beträgt der Kontrast des Texts mindestens 4,5:1 und der des Chevrons mindestens 3:1

#### Scenario: Fehler und Warnung bei Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Protanopie ist an
- **WHEN** eine Warnung „vor 3 Tagen“ und ein Ladefehler zugleich sichtbar sind
- **THEN** trägt die Warnung ein Dreieck und der Fehler ein Achteck, jeweils mit Text

### Requirement: Kontrast erhöhen

Ist in den iOS-Bedienungshilfen „Kontrast erhöhen“ an, MUST die App kontrastreichere Rollen nutzen: Sekundärtext und Statusfarben mindestens 7:1, Platzhalter 5,5:1, Trennlinien, Kanten von Panels, Konturen von Feldern und Signaltasten sowie die Segment-Auswahl 3:1 und Schrift auf gefüllten Tasten 7:1.

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist in den iOS-Einstellungen an
- **WHEN** der Nutzer die App öffnet
- **THEN** sind Sekundärtext, Trennlinien und Platzhalter deutlich kräftiger als ohne die Einstellung, und Panels, Felder und Signaltasten tragen eine deutliche Kontur

### Requirement: Einheitliches Zeitformat

Uhr-Dauern in Training und Cardio (Pause, Trainingszeit, Schnellwahl, Vorgaben, Phasendauer, Cardio-Dauer, Countdown) SHALL als „m:ss“ ohne führende Null erscheinen („3:00“, „0:45“), ab einer Stunde als „h:mm:ss“ („1:02:03“). Eine Einheit MUST nur dort stehen, wo die Zahl sonst mehrdeutig wäre, etwa im Fließtext („18:20 min“, „1:02:40 h“), nicht hinter beschrifteten Uhren wie „Dauer 0:00“. Gerundete Dauern in Listen und Statistik bleiben bei Minuten bzw. Stunden („30 min“, „1:42 h“).

#### Scenario: Cardio-Dauer ohne Einheit
- **GIVEN** eine laufende Cardio-Einheit seit 90 s
- **WHEN** der Nutzer die Live-Ansicht ansieht
- **THEN** steht unter „Dauer“ „1:30“ ohne „min“

#### Scenario: Pausen-Schnellwahl
- **GIVEN** die Standard-Shortcuts des Pausentimers
- **WHEN** der Nutzer die große Timeransicht öffnet
- **THEN** zeigt die Schnellwahl „1:00“, „2:00“ und „3:00“

#### Scenario: Trainingszeit kurz nach dem Start
- **GIVEN** ein Training läuft seit einer Sekunde
- **WHEN** die Übersicht die Karte für heute zeigt
- **THEN** steht dort „Trainingszeit 0:01“, nicht „00:01“

#### Scenario: Cardio über eine Stunde im Kalendertag
- **GIVEN** eine Cardio-Einheit von 65 Minuten
- **WHEN** der Nutzer den Tag in der Übersicht öffnet
- **THEN** beginnt ihre Zeile mit „1:05:00 h“

### Requirement: Vorgaben einer Dauerwahl

Die Vorgaben einer Dauerwahl, etwa für einen neuen Pausen-Shortcut oder die Dauer einer Cardio-Phase, SHALL in gleich breiten Spalten zu je drei stehen, auch bei Textgröße 2.

#### Scenario: Neuer Pausen-Shortcut
- **GIVEN** „Neuer Timer“ ist offen
- **WHEN** der Nutzer die Vorgaben ansieht
- **THEN** stehen 0:30, 1:00 und 1:30 sowie 2:00, 3:00 und 5:00 in zwei Reihen zu je drei gleich breiten Feldern, auch bei Textgröße 2

#### Scenario: Dauer einer Cardio-Phase
- **GIVEN** der Editor einer Vorlagenphase ist offen
- **WHEN** der Nutzer die Vorgaben der Dauer ansieht
- **THEN** stehen 1:00, 2:00 und 3:00 sowie 4:00, 5:00 und 10:00 in zwei Reihen zu je drei gleich breiten Feldern

### Requirement: Signal nur als Fläche

Die Signalfarbe SHALL nur als Fläche erscheinen: für die Hauptaktion, laufenden Fortschritt und das, was gerade läuft. Sie MUST nie Text- oder Symbolfarbe sein und nie allein Information tragen. Je Screen gibt es höchstens eine Signaltaste und vier sichtbare Signalgruppen; die erledigten Satz-Haken einer Übung zählen als eine. Hell und mit „Kontrast erhöhen“ trägt jede Signalfläche eine Kontur in Textfarbe.

#### Scenario: Signaltaste im Hellmodus
- **GIVEN** Hellmodus und ein geplantes Training für heute
- **WHEN** die Übersicht die Taste „Starten“ zeigt
- **THEN** ist die Taste mit der Signalfarbe gefüllt, trägt eine Kontur in Textfarbe und ihre Beschriftung steht in dunkler Tinte

#### Scenario: Erledigte Sätze als eine Gruppe
- **GIVEN** eine Übung mit fünf Sätzen, von denen vier erledigt sind
- **WHEN** das Training angezeigt wird
- **THEN** sind die vier Haken Quadrate in der Signalfarbe, sie zählen als eine Signalgruppe und der Screen zeigt höchstens vier Signalgruppen

### Requirement: Aktionen ohne Farbe erkennbar

Jede Aktion SHALL ohne Farbe an ihrer Form erkennbar sein. Kein tippbares Element besteht nur aus Text; jede Aktion hat eine dieser Formen: Taste mit Fläche (Signal, tonal oder destruktiv), Zeilenaktion mit vorangestelltem Aktionssymbol in einem gerahmten Quadrat, Verweis mit nachgestelltem Chevron oder Werkzeugtaste. Beschriftungen von Aktionen stehen halbfett und MUST nie unterstrichen sein. Text ohne Fläche ist nur im gestapelten Dialog unter einer gefüllten Taste erlaubt.

#### Scenario: Satz hinzufügen
- **GIVEN** eine Übungskarte im Training
- **WHEN** der Nutzer die Aktion „Satz hinzufügen“ sucht
- **THEN** steht vor der Beschriftung ein gerahmtes Plus-Symbol und die ganze Zeile ist mindestens 44 pt hoch tippbar

#### Scenario: Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Deuteranopie ist an
- **WHEN** der Nutzer die Übersicht ansieht
- **THEN** erkennt er jede Aktion an Taste, Aktionssymbol, Chevron oder Werkzeugtaste

### Requirement: Auswahl als Umkehrung

Ausgewählte Zustände SHALL als Umkehrung erscheinen: Fläche in Textfarbe, Inhalt in der Gegenfarbe. Das gilt für den gewählten Tab, den gewählten Chip, den gewählten Kalendertag, die gewählte Schnellwahl und den eingeschalteten Schalter. Gewählte Chips MUST zusätzlich einen Haken tragen, damit sie sich von Tasten unterscheiden; gewählte Kalendertage sind Quadrate mit kleiner Rundung. Segment-Steuerungen zeigen die Auswahl mit ihrem Daumen. Die Signalfarbe markiert keine Auswahl.

#### Scenario: Gewählter Datums-Chip
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Gestern“ wählt
- **THEN** ist „Gestern“ eine Fläche in Textfarbe mit Haken und VoiceOver sagt „ausgewählt“

#### Scenario: Mahlzeit im Hinzufügen-Sheet
- **GIVEN** das Hinzufügen-Sheet ist offen
- **WHEN** der Nutzer in der Mahlzeit-Auswahl „Mittag“ wählt
- **THEN** trägt „Mittag“ den Daumen des Segments mit fettem Label statt einer Fläche in Textfarbe, und VoiceOver sagt „ausgewählt“

#### Scenario: Eingeschalteter Schalter
- **GIVEN** ein eingeschalteter Schalter in den Einstellungen
- **WHEN** er angezeigt wird
- **THEN** ist seine Spur in Textfarbe und nicht in der Signalfarbe

### Requirement: Anzeigen und Kennungen

Zahlen mit Einheit ab 17 pt, Timer, eingetragene Satzwerte mit ihren Platzhaltern und Skalenbeschriftungen SHALL als Anzeigen in Geist Mono stehen; Wörter daneben, Sätze, Tasten, Chips und Werte in Listen stehen in Geist. Kennungen sind Beschriftungen in Geist Mono und Versalien mit höchstens zwei Wörtern und 20 Zeichen, „ß“ wird zu „SS“; ein zu langer Abschnittskopf erscheint in normaler Schreibung. VoiceOver MUST Kennungen in normaler Schreibung und eine Anzeige als Zahl mit Einheit ansagen.

#### Scenario: Gewicht als Anzeige
- **GIVEN** ein Check-in mit 82,4 kg
- **WHEN** die Gewichtskarte angezeigt wird
- **THEN** steht „82,4“ in Geist Mono ohne breite Lücke vor dem Komma, „kg“ klein daneben, und VoiceOver sagt „82,4 Kilogramm“

#### Scenario: Kennung mit ß
- **GIVEN** ein Abschnitt „Maße“
- **WHEN** sein Kopf als Kennung erscheint
- **THEN** steht dort „MASSE“ und VoiceOver liest „Maße“

### Requirement: Skala statt Ring

Fortschritt SHALL als gerade Skala mit Zeiger dargestellt werden, nicht als Ring: Spur, Füllung bis zum aktuellen Wert und ein Zeiger in Textfarbe, der die Spur überragt; die Leitskala trägt Teilstriche bei 0, 25, 50, 75 und 100 %. Die Zahl daneben trägt die Information. Über dem Ziel MUST die Skala voll in Warnfarbe mit einer Kerbe am Ende erscheinen, dazu ein Warnsymbol und Text wie „312 kcal über Ziel“. Makroskalen sind einfarbig.

#### Scenario: Kalorien unter dem Ziel
- **GIVEN** 1.264 von 2.400 kcal sind gegessen
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** steht „1.136 kcal übrig“ als Anzeige, darunter eine Skala mit dem Zeiger etwa in der Mitte, und VoiceOver sagt „1.264 von 2.400 Kilokalorien“

#### Scenario: Über dem Ziel
- **GIVEN** 2.712 von 2.400 kcal sind gegessen
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** ist die Skala voll in Warnfarbe mit Kerbe am Ende und daneben stehen Warnsymbol und „312 kcal über Ziel“

### Requirement: Anzeigefenster für Laufendes

Was gerade läuft, SHALL in einem Anzeigefenster erscheinen: Pausenleiste, große Timeransicht, minimiertes Training und Bestätigung. Das Anzeigefenster MUST in Hell und Dunkel dunkel sein, schwebt mit Kante und Schatten über dem Inhalt und zeigt Statusfarben in ihren Werten für den Dunkelmodus. Mit „Kontrast erhöhen“ nutzt es kontrastreichere Rollen.

#### Scenario: Pause im Hellmodus
- **GIVEN** Hellmodus und eine laufende Pause
- **WHEN** die Pausenleiste erscheint
- **THEN** ist sie ein dunkles Fenster mit heller Schrift und Signalbalken über dem hellen Inhalt

#### Scenario: Bestätigung im Hellmodus
- **GIVEN** Hellmodus
- **WHEN** ein Check-in gesichert wird
- **THEN** erscheint die Bestätigung „Check-in gesichert“ oben als dunkles Fenster

### Requirement: Farbwelten

Die App SHALL unter „Mehr › Darstellung“ die Farbwelten „Signal“ (Signalgelb, Standard), „Mint“ (wie das App-Symbol) und „Iris“ (Violett) anbieten, je mit Vorschau in Hell und Dunkel. Eine Farbwelt MUST nur die Signalfarbe ändern; Flächen, Texte, Bedeutungs- und Statusfarben bleiben gleich. Die Wahl wirkt sofort ohne Neustart und bleibt nur auf dem Gerät. Widgets und Live Activity zeigen immer die Farbwelt Signal.

#### Scenario: Farbwelt wechseln
- **GIVEN** die App zeigt die Farbwelt Signal
- **WHEN** der Nutzer unter „Mehr › Darstellung“ das Panel „Mint“ tippt
- **THEN** sind Signaltasten, Skalenfüllungen und erledigte Satz-Haken sofort mint, ohne Sichern und ohne Neustart, die Seite bleibt offen und „Mint“ ist ausgewählt

#### Scenario: Bedeutungsfarben bleiben fest
- **GIVEN** die Farbwelt Iris und ein überschrittenes Fettziel
- **WHEN** die Übersicht die Makros zeigt
- **THEN** steht „über Ziel“ weiter in Warnfarbe mit Warnsymbol, und Texte, Flächen und Kanten sehen aus wie in der Farbwelt Signal

#### Scenario: Live Activity bleibt Signal
- **GIVEN** die Farbwelt Mint und eine laufende Pause
- **WHEN** der Nutzer den Sperrbildschirm ansieht
- **THEN** zeigt die Live Activity den Pausenbalken in Signalgelb, und die Seite „Darstellung“ nennt das in ihrer Fußnote

#### Scenario: Farbwelt mit VoiceOver wählen
- **GIVEN** VoiceOver ist aktiv und die Farbwelt Mint gewählt
- **WHEN** der Fokus auf dem Panel „Mint“ liegt
- **THEN** liest VoiceOver „Mint, wie das App-Symbol, ausgewählt“ als ein Element, und die Vorschau liest es nicht vor

### Requirement: Uhrzeit- und Dauerauswahl

Uhrzeiten SHALL über ein Stunden- und ein Minutenraster mit sichtbarem Umschalter „Stunde | Minute“ sowie Minus und Plus mit Schrittweite und Einheit („−5 min“) gewählt werden; nach der Minute klappt die Auswahl zu. Eine leere Uhrzeit öffnet mit einem gekennzeichneten Vorschlag („Vorschlag 23:00“); gesetzt wird erst die gewählte Zeit oder „23:00 übernehmen“. Dauern werden über Minus, Plus und Vorschläge gewählt.

#### Scenario: Vorschlag übernehmen
- **GIVEN** „Zu Bett“ ist leer und zeigt „Vorschlag 23:00“
- **WHEN** der Nutzer „23:00 übernehmen“ tippt
- **THEN** steht 23:00 in der Zeile und die Auswahl klappt zu

### Requirement: Datum im Check-in per Chips

Der Check-in SHALL das Datum über die Chips „Heute · Gestern · Anderer Tag“ wählen; „Anderer Tag“ klappt den Monatskalender unter den Chips auf, ohne zweites Sheet.

#### Scenario: Datum im Check-in
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer den Chip „Gestern“ antippt
- **THEN** ist „Gestern“ gewählt, der Check-in gilt für gestern und es öffnet sich weder ein Kalender noch ein weiteres Sheet

#### Scenario: Anderer Tag im Check-in
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer den Chip „Anderer Tag“ antippt
- **THEN** klappt unter den Chips ein Monatskalender auf und der angetippte Tag gilt für den Check-in, ohne zweites Sheet
