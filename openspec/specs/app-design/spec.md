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

Die App SHALL Farben ausschließlich über benannte Rollen verwenden: Seite, Panel, Feld, Kante, Trenner, Spur, Steuerkontur, Primär-, Sekundär- und Platzhaltertext, Akzent, Signal mit Signal-Inhalt, Akzenttext, Kicker, Info, die drei Makrofarben, erledigte Tönung, Auswahlfläche und -rahmen, Warnung und Destruktiv. Jede Farbwelt hat eine Familie von Neutralen und einen Stil: Graphit (warm, dunkel mit Akzent), Iris (warm, flach) oder Mitternacht (blau, Tiefe). Panels grenzt eine feine Kante ab.

#### Scenario: Dunkelmodus-Grundfarben
- **GIVEN** die Farbwelt Graphit und der Dunkelmodus sind aktiv
- **WHEN** ein beliebiger Hauptbereich angezeigt wird
- **THEN** ist die Seite fast schwarz und warm, Panels tragen eine feine Kante, höchstens eine Taste ist mit der Signalfarbe gefüllt und destruktive Aktionen sind rot

#### Scenario: Keine fest codierten Farben
- **GIVEN** ein beliebiger Screen der App
- **WHEN** zwischen Hell- und Dunkelmodus oder zwischen Farbwelten gewechselt wird
- **THEN** wechseln alle Flächen-, Text- und Akzentfarben gemeinsam und es bleiben keine Elemente in der Farbe des anderen Modus oder der anderen Welt stehen

#### Scenario: Mitternacht dunkel
- **GIVEN** die Farbwelt Mitternacht und der Dunkelmodus sind aktiv
- **WHEN** die Übersicht angezeigt wird
- **THEN** ist die Seite mitternachtsblau, Panels liegen eine Stufe heller mit feiner Kante, der Kicker der Jetzt-Karte steht in Mint und die Makros sind farbig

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

Die Hauptnavigation SHALL eine schwebende, gerundete Leiste am unteren Rand mit dauerhaft beschrifteten Icons sein. Der aktive Tab MUST als Auswahlform markiert sein: Auswahlfläche mit Rahmen in Akzenttext, Symbol in Akzenttext und Beschriftung in Textfarbe 600; die übrigen stehen in Sekundärtext. Die Leiste enthält in dieser Reihenfolge die Bereiche Übersicht, Check-in, Essen, Training und Mehr.

#### Scenario: Tab wechseln
- **GIVEN** der Tab „Übersicht“ ist aktiv
- **WHEN** der Nutzer „Training“ antippt
- **THEN** wird der Trainingsbereich angezeigt und „Training“ ist als Fläche mit Rahmen hervorgehoben, ohne weiße Füllung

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

Das Ergebnis einer Aktion SHALL kurz bestätigt werden (dunkle Bestätigung im Anzeigefenster oben, Haptik, VoiceOver-Ansage), Fehler MUST sichtbar und angesagt werden. Haptik SHALL nur für bedeutsame Momente erfolgen: Auswahl, Bestätigen, Löschen, Erfolg, Warnung und Fehler. Eine Bestätigung DARF eine Aktion wie „Rückgängig“ tragen: tonale Text-Taste ab 44 pt, mindestens 5 Sekunden sichtbar, löst höchstens einmal aus und wird angesagt; nur sie ist antippbar.

#### Scenario: Bestätigung einer Aktion
- **GIVEN** eine Aktion ist erfolgreich abgeschlossen
- **WHEN** der Screen sie bestätigt
- **THEN** erscheint oben kurz eine dunkle Bestätigung mit Haken-Quadrat und Text, in Hell und Dunkel gleich, das Gerät gibt eine leichte Haptik, VoiceOver sagt den Text an und die Bestätigung verschwindet nach etwa 1,6 Sekunden von selbst

#### Scenario: Fehler wird angesagt
- **GIVEN** VoiceOver ist aktiv
- **WHEN** eine Fehlermeldung erscheint
- **THEN** sagt VoiceOver sie sofort an und das Gerät gibt die Fehler-Haptik

#### Scenario: Bestätigung mit Rückgängig
- **GIVEN** der Nutzer hat Skyr über „+“ in „Zuletzt verwendet“ zu den Snacks hinzugefügt
- **WHEN** die Bestätigung erscheint und er zweimal schnell auf „Rückgängig“ tippt
- **THEN** steht rechts in der Kapsel (bei großer Schrift darunter) die Taste „Rückgängig“, VoiceOver hört „… Rückgängig möglich.“, die Aktion läuft genau einmal, und ohne Tipp verschwindet die Kapsel frühestens nach 5 Sekunden

### Requirement: Haptik im Jahresrückblick

Der Jahresrückblick SHALL als einzige Ansicht auch Kartenwechsel und Höhepunkte spürbar machen (Spec `year-review`, „Sounds und Haptik der Karten“). Andere Navigation bleibt ohne Haptik.

#### Scenario: Navigation außerhalb
- **GIVEN** die Übersicht ist offen
- **WHEN** der Nutzer den Tab wechselt oder eine Seite öffnet
- **THEN** gibt das Gerät dafür keine Haptik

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

Alle Textrollen SHALL auf Seite, Panel, Feld und gedrückter Zeile in Hell und Dunkel mindestens 4,5:1 erreichen (WCAG 2.2 AA), auch auf Tönung, Auswahl und Glow-Hellpunkt; Warnung, Rot, Status, Akzenttext und Platzhalter gelten als Text, die Signalfarbe ist nie Text. Zeiger, Steuerkonturen, Symbole und Makrofarben erreichen gegen Fläche bzw. Spur mindestens 3:1. Warnung und Rot MUST sich im Farbton und im Symbol (Dreieck bzw. Achteck) unterscheiden.

#### Scenario: Verweis im Hellmodus
- **GIVEN** Hellmodus
- **WHEN** „Alle anzeigen ›“ in Akzenttext mit Chevron auf dem Seitenhintergrund steht
- **THEN** beträgt der Kontrast des Texts mindestens 4,5:1 und der des Chevrons mindestens 3:1

#### Scenario: Fehler und Warnung bei Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Protanopie ist an
- **WHEN** eine Warnung „vor 3 Tagen“ und ein Ladefehler zugleich sichtbar sind
- **THEN** trägt die Warnung ein Dreieck und der Fehler ein Achteck, jeweils mit Text

### Requirement: Kontrast erhöhen

Ist in den iOS-Bedienungshilfen „Kontrast erhöhen“ an, MUST die App kontrastreichere Rollen nutzen: Sekundärtext, Akzenttext und Statusfarben mindestens 7:1, Platzhalter 5,5:1, Trennlinien, Kanten von Panels, Konturen von Feldern und Signaltasten sowie die Auswahl 3:1 und Schrift auf gefüllten Tasten 7:1. Glow und Verläufe entfallen; Mitternacht hell zeigt dann keinen Akzenttext und ist ganz flach, Graphit dunkel behält den Akzenttext und verliert die Tönung erledigter Sätze.

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist in den iOS-Einstellungen an
- **WHEN** der Nutzer die App öffnet
- **THEN** sind Sekundärtext, Trennlinien und Platzhalter deutlich kräftiger als ohne die Einstellung, und Panels, Felder und Signaltasten tragen eine deutliche Kontur

#### Scenario: Mitternacht ohne Glow
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und „Kontrast erhöhen“ ist an
- **WHEN** die Übersicht mit einem geplanten Training erscheint
- **THEN** trägt die Jetzt-Karte keinen Glow, der Kalorienbogen ist einfarbig und die erledigte Satzzeile bleibt getönt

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

Die Signalfarbe SHALL nur als Fläche erscheinen: für die Hauptaktion, laufenden Fortschritt und das, was gerade läuft. Sie MUST nie Text- oder Symbolfarbe sein und nie allein Information tragen; farbiger Text nutzt die eigene Rolle Akzenttext. Je Screen gibt es höchstens eine Signaltaste und vier Signalgruppen; die erledigten Satz-Haken einer Übung zählen als eine, Glow, Tönungen, Akzenttext und Makrofarben zählen nicht. Hell und mit „Kontrast erhöhen“ trägt jede Signalfläche eine Kontur.

#### Scenario: Signaltaste im Hellmodus
- **GIVEN** Hellmodus und ein geplantes Training für heute
- **WHEN** die Übersicht die Taste „Starten“ zeigt
- **THEN** ist die Taste mit der Signalfarbe gefüllt, trägt eine Kontur in Textfarbe und ihre Beschriftung steht in dunkler Tinte

#### Scenario: Erledigte Sätze als eine Gruppe
- **GIVEN** eine Übung mit fünf Sätzen, von denen vier erledigt sind
- **WHEN** das Training angezeigt wird
- **THEN** sind die vier Haken Quadrate in der Signalfarbe, sie zählen als eine Signalgruppe und der Screen zeigt höchstens vier Signalgruppen

### Requirement: Aktionen ohne Farbe erkennbar

Jede Aktion SHALL ohne Farbe an ihrer Form erkennbar sein. Kein tippbares Element besteht nur aus Text; jede Aktion ist eine Taste mit Fläche, eine Zeilenaktion mit gerahmtem Aktionssymbol, ein Verweis mit Chevron oder eine Werkzeugtaste. Beschriftungen von Zeilenaktionen und Verweisen stehen in 500, Inhaltszeilen wie Speisen und Pläne in 600; Verweise nutzen Akzenttext. Beschriftungen MUST nie unterstrichen sein.

#### Scenario: Satz hinzufügen
- **GIVEN** eine Übungskarte im Training
- **WHEN** der Nutzer die Aktion „Satz hinzufügen“ sucht
- **THEN** steht vor der Beschriftung ein gerahmtes Plus-Symbol und die ganze Zeile ist mindestens 44 pt hoch tippbar

#### Scenario: Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Deuteranopie ist an
- **WHEN** der Nutzer die Übersicht ansieht
- **THEN** erkennt er jede Aktion an Taste, Aktionssymbol, Chevron oder Werkzeugtaste

### Requirement: Auswahl mit Rahmen

Ausgewählte Zustände SHALL als Auswahlform erscheinen: Auswahlfläche mit 1,5-pt-Rahmen in Akzenttext, innen gezeichnet, Inhalt in Textfarbe 600. Das gilt für Tab, Chip, Segment, Kalendertag, Monats- und Jahreswahl sowie Zeit- und Dauerwahl. Gewählte Chips MUST zusätzlich einen Haken tragen. Umkehrung bleibt nur für den Schalter (an), das Initialen-Quadrat, das Auswahlquadrat der Farbwelt und die aktuelle Satznummer der Kurzansicht. Die Signalfarbe markiert keine Auswahl.

#### Scenario: Gewählter Datums-Chip
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Gestern“ wählt
- **THEN** ist „Gestern“ eine Auswahlfläche mit Rahmen und Haken und VoiceOver sagt „ausgewählt“

#### Scenario: Mahlzeit im Hinzufügen-Sheet
- **GIVEN** das Hinzufügen-Sheet ist offen
- **WHEN** der Nutzer in der Mahlzeit-Auswahl „Mittag“ wählt
- **THEN** trägt „Mittag“ den Daumen des Segments mit Rahmen und fettem Label, und VoiceOver sagt „ausgewählt“

#### Scenario: Eingeschalteter Schalter
- **GIVEN** ein eingeschalteter Schalter in den Einstellungen
- **WHEN** er angezeigt wird
- **THEN** ist seine Spur in Textfarbe und nicht in der Signalfarbe

### Requirement: Anzeigen und Kennungen

Zahlen mit Einheit ab 17 pt, Timer, Satzwerte mit Platzhaltern und Skalenbeschriftungen SHALL als Anzeigen in Geist Mono stehen; Wörter, Sätze, Tasten und Werte in Listen in Geist. Abschnittstitel stehen in Geist 600 in normaler Schreibung als Überschrift. Kennungen in Geist Mono und Versalien mit höchstens zwei Wörtern und 20 Zeichen bleiben für Panelköpfe, Kicker, Satz-Chips, Spaltenköpfe und das Anzeigefenster. VoiceOver MUST Kennungen normal und Anzeigen mit Einheit ansagen.

#### Scenario: Gewicht als Anzeige
- **GIVEN** ein Check-in mit 82,4 kg
- **WHEN** die Gewichtskarte angezeigt wird
- **THEN** steht „82,4“ in Geist Mono ohne breite Lücke vor dem Komma, „kg“ klein daneben, und VoiceOver sagt „82,4 Kilogramm“

#### Scenario: Kennung mit ß
- **GIVEN** ein Panel „Maße“
- **WHEN** sein Kopf als Kennung erscheint
- **THEN** steht dort „MASSE“ und VoiceOver liest „Maße“

#### Scenario: Abschnittstitel in Geist
- **GIVEN** die Essen-Seite mit der Mahlzeit „Frühstück“
- **WHEN** der Abschnitt angezeigt wird
- **THEN** steht „Frühstück“ in Geist 600 in Textfarbe als Überschrift, rechts der Wert „380 kcal“ in Sekundärtext

### Requirement: Skala statt Ring

Fortschritt SHALL als gerade Skala mit Zeiger dargestellt werden: Spur, Füllung bis zum aktuellen Wert und ein Zeiger in Textfarbe, der die Spur überragt; die Leitskala trägt Teilstriche bei 0, 25, 50, 75 und 100 %. Einzige Ausnahme in allen Welten ist der Kalorienbogen. Über dem Ziel MUST die Skala voll in Warnfarbe mit Kerbe erscheinen, dazu Warnsymbol und Text. Makros bleiben gerade Balken, jetzt in ihrer Domänenfarbe.

#### Scenario: Kalorien unter dem Ziel
- **GIVEN** 1.264 von 2.400 kcal sind gegessen und die Textgröße ist 1,3 oder größer
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** steht „1.136 kcal übrig“ als Anzeige, darunter eine Skala mit dem Zeiger etwa in der Mitte, und VoiceOver sagt „1.264 von 2.400 Kilokalorien“

#### Scenario: Über dem Ziel
- **GIVEN** 2.712 von 2.400 kcal sind gegessen und die Textgröße ist 1,3 oder größer
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** ist die Skala voll in Warnfarbe mit Kerbe am Ende und daneben stehen Warnsymbol und „über Ziel“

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

Die App SHALL unter „Mehr › Darstellung“ die Farbwelten „Graphit“ (Limette, Standard), „Mitternacht“ (Mint auf Blau wie das App-Symbol, mit Tiefe) und „Iris“ (Lavendel) anbieten, je mit Vorschau in Hell und Dunkel. Bedeutungs-, Status- und Makrofarben MUST in allen Welten gleich sein; Iris ändert gegenüber Graphit nur das Signal, Mitternacht hat eigene Flächen. Die Wahl wirkt sofort, bleibt nur auf dem Gerät, und eine gespeicherte Welt „Mint“ lädt als Mitternacht.

#### Scenario: Farbwelt wechseln
- **GIVEN** die App zeigt die Farbwelt Graphit
- **WHEN** der Nutzer unter „Mehr › Darstellung“ das Panel „Mitternacht“ tippt
- **THEN** sind Flächen, Signaltasten, Skalenfüllungen und erledigte Satz-Haken sofort in Mitternacht, ohne Sichern und ohne Neustart, die Seite bleibt offen und „Mitternacht“ ist ausgewählt

#### Scenario: Bedeutungsfarben bleiben fest
- **GIVEN** die Farbwelt Iris und ein überschrittenes Fettziel
- **WHEN** die Übersicht die Makros zeigt
- **THEN** steht „über Ziel“ weiter in Warnfarbe mit Warnsymbol, und Texte, Flächen, Kanten und Makrofarben sehen aus wie in der Farbwelt Graphit

#### Scenario: Live Activity bleibt Signal
- **GIVEN** die Farbwelt Mitternacht und eine laufende Pause
- **WHEN** der Nutzer den Sperrbildschirm ansieht
- **THEN** zeigen Widgets und Live Activity den Pausenbalken in Limette der Farbwelt Graphit, und die Seite „Darstellung“ nennt das in ihrer Fußnote

#### Scenario: Farbwelt mit VoiceOver wählen
- **GIVEN** VoiceOver ist aktiv und die Farbwelt Mitternacht gewählt
- **WHEN** der Fokus auf dem Panel „Mitternacht“ liegt
- **THEN** liest VoiceOver „Mitternacht, Mint auf Blau wie das App-Symbol, ausgewählt“ als ein Element, und die Vorschau liest es nicht vor

#### Scenario: Gespeicherte Welt Mint
- **GIVEN** auf dem Gerät ist die frühere Farbwelt „Mint“ gespeichert
- **WHEN** die App startet
- **THEN** erscheint sie in Mitternacht, „Mitternacht“ ist unter „Darstellung“ ausgewählt und das nächste Speichern schreibt die neue Kennung

#### Scenario: Farbwelt als Einzelauswahl
- **GIVEN** die Farbwelt Graphit ist gewählt
- **WHEN** der Nutzer „Mehr › Darstellung“ öffnet
- **THEN** trägt nur das Panel „Graphit“ rechts das Auswahlquadrat mit Haken und die Kante in Textfarbe, und „Mitternacht“ und „Iris“ zeigen dort kein leeres Kästchen

### Requirement: Eigene Farben des Jahresrückblicks

Die Karten des Jahresrückblicks, seine Karte in der Übersicht und sein Teilen-Bild SHALL eigene benannte Farbrollen nutzen, die in allen Farbwelten sowie in Hell und Dunkel gleich sind, und Zahlen in Geist setzen. Das ist die einzige Ausnahme von „Farbrollen“, „Signal nur als Fläche“ und den Leitzahlen in „Typografie“. Text MUST mindestens 4,5:1 erreichen, mit „Kontrast erhöhen“ 7:1. Die Prüfseite auffälliger Sätze nutzt die normalen Rollen.

#### Scenario: Farbwelt gewechselt
- **GIVEN** der Nutzer wechselt die Farbwelt und auf Dunkel
- **WHEN** er den Jahresrückblick öffnet
- **THEN** haben die Karten dieselben Farben wie zuvor, die Prüfseite die der gewählten Farbwelt

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist aktiv
- **WHEN** eine Karte erscheint
- **THEN** erreicht jeder Text mindestens 7:1 auf seiner Fläche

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

### Requirement: Tiefe in der Farbwelt Mitternacht

Die Farbwelt Mitternacht SHALL im Dunkeln Tiefe zeigen: Flächen dürfen sich stärker abstufen, die Jetzt-Karte bzw. das laufende Pausenfenster trägt genau einen statischen Glow im Signal, Kalorienbogen und Pausenbalken tragen einen Verlauf von Teal zu Mint, erledigte Satzzeilen und Auswahlflächen sind getönt. Glow und Verlauf MUST mit „Kontrast erhöhen“ entfallen; hell bleibt nur der Akzenttext. Iris bleibt flach, Graphit zeigt nur dunkel Akzent und Tönung.

#### Scenario: Ein Glow je Screen
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und ein geplantes Training
- **WHEN** die Übersicht erscheint
- **THEN** trägt nur die Jetzt-Karte einen Glow, und Bogen und Pausenbalken zeigen einen Verlauf

#### Scenario: Pause läuft
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und ein Training mit laufender Pause
- **WHEN** das Training angezeigt wird
- **THEN** trägt das Pausenfenster den Glow und die Übungskarte nicht

### Requirement: Akzenttext

Die App SHALL eine eigene Rolle Akzenttext haben: in Graphit dunkel Limette, in Mitternacht Mint (hell ein dunkles Grün), in Graphit hell, im Anzeigefenster von Graphit und in Iris gleich der Textfarbe. Akzenttext steht nur für Kicker, das Symbol des gewählten Tabs, Live-Werte und Verweise mit Chevron. Er MUST nie das einzige Zeichen einer Aktion sein und nie für Tastenbeschriftungen, Fließtext, Werte in Listen, Warnung, Fehler, Status oder Makros stehen.

#### Scenario: Verweis in Mitternacht
- **GIVEN** die Farbwelt Mitternacht und Dunkelmodus
- **WHEN** „Alle anzeigen ›“ erscheint
- **THEN** steht die Beschriftung in Mint, der Chevron in Steuerfarbe und die Aktion ist an ihm erkennbar

#### Scenario: Graphit ohne Akzent
- **GIVEN** die Farbwelt Graphit im Hellmodus
- **WHEN** der Kicker „HEUTE · TRAINING“ erscheint
- **THEN** steht er in Sekundärtext, und kein Text trägt die Signalfarbe

#### Scenario: Graphit dunkel mit Limette
- **GIVEN** die Farbwelt Graphit im Dunkelmodus
- **WHEN** die Übersicht mit einem geplanten Training erscheint
- **THEN** stehen der Kicker „HEUTE · TRAINING“ und das Symbol des gewählten Tabs in Limette, Werte und Fließtext bleiben in Textfarbe

### Requirement: Akzent in Graphit dunkel

Die Standardwelt Graphit SHALL im Dunkeln auf Seite und Sheet Akzenttext und Kicker in Limette zeigen und erledigte Satzzeilen zu 9 % in Limette über dem Panel tönen. Hell und im Anzeigefenster bleibt Graphit flach, weil Limette auf Papier als Text keinen Kontrast erreicht. Mit „Kontrast erhöhen“ MUST die Tönung entfallen; Akzenttext bleibt nur, weil er dort 7:1 hält. Glow und Verlauf bleiben Mitternacht vorbehalten.

#### Scenario: Erledigter Satz in Graphit dunkel
- **GIVEN** die Farbwelt Graphit, Dunkelmodus und ein Training mit einem erledigten Satz
- **WHEN** das Training angezeigt wird
- **THEN** liegt die erledigte Satzzeile auf einer leichten Limettentönung, der Haken bleibt Signal und Werte, Sekundärtext und Platzhalter bleiben lesbar

#### Scenario: Graphit dunkel mit „Kontrast erhöhen“
- **GIVEN** die Farbwelt Graphit, Dunkelmodus und „Kontrast erhöhen“ ist an
- **WHEN** ein Training mit erledigtem Satz erscheint
- **THEN** ist die erledigte Zeile ungetönt, und der Kicker steht in Limette mit mindestens 7:1

### Requirement: Schnellwahl und Segmente bei großer Schrift

Schnellwahl-Chips im Datums-Kalender SHALL mit der Textgröße wachsen und MUST nie schrumpfen; sie haben Schrift und Höhe von „Heute“ und „Gestern“ und brechen in Zeilen um, wenn drei Vorschläge nicht in gleich breite Spalten passen. Segment-Beschriftungen wachsen ab vergrößerter Textgröße mit, schrumpfen dann nie und brechen nur zwischen Wörtern um; passt ein Wort nicht in sein Segment, stehen die Segmente untereinander und bleiben einzeln antippbar.

#### Scenario: Zieldatum bei Textgröße 2
- **GIVEN** Textgröße 2 auf einem 320 pt breiten iPhone
- **WHEN** der Nutzer im Körperziel das Zieldatum aufklappt
- **THEN** stehen „In 8 Wochen“, „In 12 Wochen“ und „In 16 Wochen“ so groß wie „Heute“ in mehreren Zeilen, und nichts ist gekürzt

#### Scenario: Ziel-Art bei großer Schrift
- **GIVEN** eine Textgröße, bei der „Abnehmen“ nicht mehr in ein Drittel der Breite passt
- **WHEN** das Körperziel die Segmente „Aufbau“, „Halten“ und „Abnehmen“ zeigt
- **THEN** stehen sie in voller Größe untereinander, kein Wort ist getrennt, und ein Tipp auf „Abnehmen“ wählt es

### Requirement: Deckendes Pull-down-Menü

Einträge, Überschriften und Gruppenabstände eines Pull-down-Menüs SHALL auf deckendem Feld der Farbwelt liegen, mit eigenen Haarlinien zwischen den Einträgen. Eine farbige Fläche unter dem Menü, etwa die Signaltaste, MUST nicht durchscheinen. Titel stehen in Textfarbe, destruktive in Rot der Palette, Untertitel in Sekundärtext, jeweils mindestens 4,5:1 auf dem Feld.

#### Scenario: Menü über der Signaltaste
- **GIVEN** der Essen-Tab mit der Signaltaste „+“ neben „…“
- **WHEN** der Nutzer „…“ tippt und das Menü über der Taste aufgeht
- **THEN** scheint die Limette nicht durch das Menü, und „Noch keine Vorlage gespeichert.“ unter dem deaktivierten Eintrag bleibt mit mindestens 4,5:1 lesbar

### Requirement: Farbige Makros

Protein (blau), Kohlenhydrate (gelb bzw. amber) und Fett (pink) SHALL in allen Welten als Domänenfarben erscheinen: als 8-pt-Farbmarke vor dem Namen und als Füllung ihres Balkens, nur in Ernährungsansichten, in fester Reihenfolge. Farbe MUST nie allein Information tragen: Name, Wert und über dem Ziel Warnsymbol und Text stehen daneben. Makrofarben sind nie Aktion, Auswahl, Status oder Text. VoiceOver liest „Protein, 105 / 165 g, noch 60 g“.

#### Scenario: Makros im Tageskopf
- **GIVEN** 105 von 165 g Protein sind gegessen
- **WHEN** die Ernährung angezeigt wird
- **THEN** steht vor „Protein“ eine blaue Farbmarke, der Balken ist blau gefüllt und darunter steht „noch 60 g“ hervorgehoben

#### Scenario: Fett über dem Ziel
- **GIVEN** 87 von 75 g Fett sind gegessen
- **WHEN** die Ernährung angezeigt wird
- **THEN** ist der Fettbalken voll in Warnfarbe mit Kerbe, die Farbmarke bleibt pink und darunter steht „12 g über Ziel“ mit Warnsymbol

### Requirement: Kalorienbogen

Die Ernährungszusammenfassung mit Ziel SHALL die Kalorien als 270°-Bogen zeigen, unten offen, mit Zeiger und der übrigen Menge „kcal übrig“ in der Mitte; gegessen und Ziel daneben oder darunter. Über dem Ziel MUST der Bogen voll in Warnfarbe mit Kerbe erscheinen und die Mitte „über Ziel“ mit Warnsymbol zeigen. Ab Textgröße 1,3 oder mit mehr als fünf Zeichen gilt die Leitskala. Die Übersicht nutzt bis Textgröße 1,1 einen kompakten Bogen. VoiceOver liest Mitte, Summen und Grafik getrennt.

#### Scenario: Kalorien im Bogen
- **GIVEN** 1.264 von 2.400 kcal sind gegessen bei normaler Textgröße
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** steht „1.136“ mit „kcal übrig“ in der Mitte des Bogens, der Zeiger etwa in der Mitte, und VoiceOver sagt „1.136 Kilokalorien übrig“ und „1.264 von 2.400 Kilokalorien“

#### Scenario: Kompakter Bogen in der Übersicht
- **GIVEN** normale Textgröße und ein Tag mit Kalorienziel
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** ist der Bogen 28 pt niedriger als im Tab „Essen“, „1.136“ und „kcal übrig“ stehen mit Luft innerhalb des Bands, und der Tab „Essen“ zeigt den großen Bogen

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 1,3 oder größer
- **WHEN** die Ernährung angezeigt wird
- **THEN** zeigt sie statt des Bogens die Leitskala mit „0 … 2.400 Ziel“ und nichts läuft über

### Requirement: Jetzt-Panel

Was gerade dran ist, SHALL als Jetzt-Panel erscheinen: Kicker über einem großen Titel, eine Zeile Meta, optional Inhalt und genau eine Taste in voller Breite. Je Screen MUST höchstens ein Jetzt-Panel sichtbar sein. In Mitternacht dunkel trägt es den einen Glow des Screens; ohne Glow hebt es sich über Lage, Titelgröße und die eine Taste ab. Ruhetag und erledigtes Training zeigen kein Jetzt-Panel.

#### Scenario: Heutiges Training
- **GIVEN** ein geplantes Training „Ganzkörper A“ für heute
- **WHEN** die Übersicht erscheint
- **THEN** zeigt das Jetzt-Panel „HEUTE · TRAINING“, den Titel „Ganzkörper A“, die Übungen und die Signaltaste „Training starten“

#### Scenario: Ruhetag
- **GIVEN** heute ist ein Ruhetag
- **WHEN** die Übersicht erscheint
- **THEN** gibt es kein Jetzt-Panel und keinen Glow
