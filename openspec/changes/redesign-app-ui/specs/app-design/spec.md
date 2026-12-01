## MODIFIED Requirements

### Requirement: Flächen, Karten und Rundungen

Inhalte SHALL in gruppierten Karten auf dem Hintergrund liegen: Karten und gruppierte Abschnitte mit etwa 16 pt Rundung, auch mit nur einer Zeile; Sheets mit etwa 32 pt; Pillenform nur für Buttons, Chips und Toolbar-Aktionen; Kreisform für Icon-Buttons. Zeilen innerhalb einer Karte werden durch feine Trenner getrennt, nicht durch eigene Rahmen. Sheets und Dialoge MUST eine Ebene über der Seite liegen: Im Dunkelmodus sind ihre Fläche und ihre Zeilen heller als die Seite und die Zeilen heller als die Sheet-Fläche.

#### Scenario: Gruppierte Einstellungen
- **GIVEN** eine Liste zusammengehöriger Einstellungen
- **WHEN** sie angezeigt wird
- **THEN** stehen die Zeilen in einer gemeinsamen gerundeten Karte mit feinen Trennern und optionaler grauer Gruppenüberschrift darüber

#### Scenario: Sheet im Dunkelmodus
- **GIVEN** der Dunkelmodus ist aktiv
- **WHEN** ein Formular-Sheet wie der Check-in geöffnet wird
- **THEN** ist die Sheet-Fläche dunkelgrau und ihre Zeilen sind heller als die Fläche, nicht dunkler

### Requirement: Sheets und Kontextmenüs

Kleine Menüs an einem Toolbar-Knopf („…“, „+“) SHALL als iOS-Pull-down-Menü direkt am Knopf erscheinen, destruktive Einträge rot am Ende. Umfangreichere Kontextaktionen SHALL in einem gerundeten Bottom-Sheet mit dem Standard-Kopf erscheinen: Schließen links, Titel mittig. Die häufigsten Aktionen stehen als Reihe gleich breiter Icon-Text-Buttons oben; weitere Aktionen folgen in gruppierten Karten mit Icon rechts. Destruktive Aktionen MUST rot und als Zeile in einer eigenen Gruppe am Ende stehen, nie als Kachel in der oberen Reihe.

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

### Requirement: Sheets mit Griff

Alle Bottom-Sheets SHALL einen Griff oben zeigen und per Wischen nach unten, per X oder per Tippen auf den Hintergrund schließen. Ein kurzes Ziehen MUST zurückfedern. Der Kopf eines Sheets SHALL wie eine Navigationsleiste aufgebaut sein: runder Schließen-Knopf links, Titel mittig und einzeilig, eine Abschlussaktion wie „Sichern“ als kompakte Kapsel rechts, beide auf demselben 16-pt-Rand wie der Inhalt. Eine deaktivierte Abschlussaktion bleibt als blasse Akzentfläche erkennbar. Sheets MUST unterhalb der Statusleiste enden, auch mit viel Inhalt.

#### Scenario: Sheet wegwischen
- **GIVEN** ein offenes Sheet außerhalb des Trainings
- **WHEN** der Nutzer es schnell nach unten wischt
- **THEN** schließt das Sheet ohne Änderung

#### Scenario: Langes Sheet
- **GIVEN** ein Sheet mit mehr Inhalt als Bildschirmhöhe, etwa der Kalorienrechner
- **WHEN** es geöffnet wird
- **THEN** liegen Griff und Schließen-Knopf unterhalb von Uhrzeit und Akkuanzeige und der Inhalt scrollt im Sheet

### Requirement: Datumsauswahl

Datum und Uhrzeit SHALL über eine Zeile mit aktuellem Wert rechts gewählt werden. In einem Formular MUST die Auswahl direkt unter der Zeile aufklappen, ohne ein zweites Sheet zu öffnen; immer ist höchstens eine Auswahl offen. Ein Tag wird in einem Monatskalender gewählt, mit Schnellwahl wie „Heute“ und „Gestern“, wo sie passt, und mit Sprung zu Monat und Jahr über den Monatstitel. Uhrzeiten werden über ein Stunden- und ein Minutenraster mit sichtbarem Umschalter „Stunde | Minute“ sowie Minus und Plus mit angezeigter Schrittweite und Einheit („−5 min“) gewählt; nach der Minute klappt die Auswahl zu. Eine leere Uhrzeit öffnet bei einem gekennzeichneten Vorschlag („Vorschlag 23:00“), gesetzt wird erst die gewählte Zeit oder „23:00 übernehmen“, das den Vorschlag mit einem Tipp setzt und die Auswahl zuklappt. Dauern werden über Minus, Plus und Vorschläge gewählt. Drehräder und Freitexteingaben im Format JJJJ-MM-TT MUST entfallen. Ohne Formular (etwa ein Tag im Ernährungstagebuch) öffnet der Kalender im Sheet und übernimmt den Tag beim Antippen.

#### Scenario: Zeitraum für Apple Health
- **GIVEN** die Apple-Health-Prüfung
- **WHEN** der Nutzer „Von“ antippt
- **THEN** klappt unter der Zeile ein Monatskalender auf und der angetippte Tag erscheint in der Zeile

#### Scenario: Datum im Check-in
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Datum“ antippt und „Gestern“ wählt
- **THEN** zeigt die Zeile gestern, der Kalender klappt zu und es öffnet sich kein weiteres Sheet

#### Scenario: Vorschlag übernehmen
- **GIVEN** „Zu Bett“ ist leer und zeigt „Vorschlag 23:00“
- **WHEN** der Nutzer „23:00 übernehmen“ tippt
- **THEN** steht 23:00 in der Zeile und die Auswahl klappt zu

#### Scenario: Geburtsdatum
- **GIVEN** die Seite „Persönliche Daten“
- **WHEN** der Nutzer das Geburtsdatum antippt und auf den Monatstitel tippt
- **THEN** kann er erst das Jahr und dann den Monat wählen, ohne Monat für Monat zu blättern

### Requirement: Kopieren mit Bestätigung

Kopieren in die Zwischenablage MUST immer bestätigt werden: mit „Kopiert“ in der Zeile oder als kurze Pille, mit leichter Haptik und VoiceOver-Ansage. Scheitert das Kopieren, MUST „Kopieren fehlgeschlagen“ erscheinen. Eine Kopierzeile SHALL nach zwei Sekunden in ihren Ruhezustand zurückkehren, ohne dass sich das Layout verschiebt.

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

## ADDED Requirements

### Requirement: Dialoge mit Rollen

Ein Bestätigungsdialog SHALL wie ein iOS-Alert höchstens eine Standardaktion (gefüllt), destruktive Aktionen in Rot und „Abbrechen“ bzw. „Weitertrainieren“ als ruhigen Text ohne Fläche zeigen. Bei großer Schrift scrollt nur der Text, die Aktionen bleiben stehen. Eine Knopfbeschriftung MUST nur an Leerzeichen umbrechen; passt ihr längstes Wort nicht in die Breite, wird die Beschriftung verkleinert.

#### Scenario: Langes Wort bei großer Schrift
- **GIVEN** Textgröße 200 % und ein Dialog mit „Weitertrainieren“
- **WHEN** der Dialog erscheint
- **THEN** steht „Weitertrainieren“ in einer Zeile

### Requirement: Symbole wachsen mit der Schrift

Symbole im Inhalt (Zeilensymbole, Pfeile, Haken, Symbole in Knöpfen und Minus/Plus) SHALL wie SF Symbols mit der Textgröße wachsen, höchstens um den Faktor 1,75; Leisten und Tableiste bleiben fest. Gefüllte Hauptknöpfe tragen im Dunkelmodus ein tiefes Türkis mit weißer Schrift; deaktiviert bleiben sie als blasse Akzentfläche mit lesbarer, gedämpfter Schrift erkennbar.

#### Scenario: Große Schrift in „Mehr“
- **GIVEN** Textgröße 200 %
- **WHEN** der Nutzer „Mehr“ öffnet
- **THEN** sind Zeilensymbole und Pfeile größer als bei Standardgröße und stehen neben ihrem Text

#### Scenario: Deaktivierter Hauptknopf im Dunkelmodus
- **GIVEN** Dunkelmodus und „Gerätewechsel bestätigen“ ist noch nicht möglich
- **WHEN** der Nutzer „Sync & Gerät“ öffnet
- **THEN** ist die Beschriftung lesbar und der Knopf erkennbar deaktiviert

### Requirement: Farbkontrast nach WCAG

Alle Textrollen SHALL auf Seite, Karte und Feld bzw. Knopf in Hell und Dunkel mindestens 4,5:1 erreichen (WCAG 2.2 AA, wie die Human Interface Guidelines); Akzent, Warnung, Rot, Statusfarben und Platzhalter mit Hinweisen wie „zuletzt 82,5“ gelten als Text. Balken und Symbole erreichen gegenüber ihrer Spur mindestens 3:1. Warnung und Rot MUST sich auch im Farbton unterscheiden. Nur Deaktiviertes darf blasser sein.

#### Scenario: Akzenttext im Hellmodus
- **GIVEN** Hellmodus
- **WHEN** „Alle anzeigen“ in Akzentfarbe auf dem Seitenhintergrund steht
- **THEN** beträgt der Kontrast mindestens 4,5:1

### Requirement: Kontrast erhöhen

Ist in den iOS-Bedienungshilfen „Kontrast erhöhen“ an, MUST die App kontrastreichere Rollen nutzen: Sekundärtext und Statusfarben mindestens 7:1, Platzhalter 5,5:1, Trennlinien und Segment-Auswahl 3:1 und Schrift auf gefüllten Knöpfen 7:1.

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist in den iOS-Einstellungen an
- **WHEN** der Nutzer die App öffnet
- **THEN** sind Sekundärtext, Trennlinien und Platzhalter deutlich kräftiger als ohne die Einstellung
