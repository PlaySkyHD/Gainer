## RENAMED Requirements

- FROM: `### Requirement: Wasser in den Ernährungs-Einstellungen`
- TO: `### Requirement: Wasser im Menü der Ernährung`

## MODIFIED Requirements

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

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld „Lebensmittel oder Marke“ mit Barcode-Knopf rechts, dann gleich breite Schnellaktionen „Barcode“, „KI-Schätzung“, „Etikett scannen“ und „Manuell“. Direkt danach folgt der Titel „Zuletzt verwendet“ (Speisen in 600), dann ruhige Zeilen „Gespeicherte Gerichte“ und „Salz“, zuletzt der Schalter „Mehrere hinzufügen“. Eine Unterseite SHALL oben beginnen, auch wenn die Startseite gescrollt war.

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

### Requirement: Direkte Aktionen bei Gerichten und Vorlagen

Gespeicherte Gerichte SHALL im Hinzufügen-Sheet je eine tonale Werkzeugtaste „+“ (44 × 44 pt) zeigen, die das Gericht in Standardportion zur gewählten Mahlzeit hinzufügt; ein Tipp öffnet die Portion, langes Drücken „Bearbeiten“. Darunter steht „Neues Gericht anlegen“. „Gerichte und Vorlagen“ SHALL „Heute als Vorlage speichern“ (sonst mit Datum) anbieten, ohne Einträge deaktiviert mit Grund. Verweise auf das Menü „…“ MUST entfallen; es ist ein Pull-down am Knopf.

#### Scenario: Gericht bearbeiten
- **GIVEN** das gespeicherte Gericht „Overnight Oats“
- **WHEN** der Nutzer im Hinzufügen-Sheet „Gespeicherte Gerichte“ öffnet, lange auf „Overnight Oats“ drückt und „Bearbeiten“ wählt
- **THEN** öffnet der Editor des Gerichts, ohne Umweg über das Menü „…“, und der Tag bleibt unverändert

#### Scenario: Gericht mit Plus hinzufügen
- **GIVEN** das Hinzufügen-Sheet für das Frühstück zeigt „Gespeicherte Gerichte“ mit „Overnight Oats“ (Portion 1×)
- **WHEN** der Nutzer auf „+“ neben „Overnight Oats“ tippt
- **THEN** stehen seine Bestandteile in Standardportion im Frühstück, das Sheet schließt, und die Bestätigung bietet „Rückgängig“ an; VoiceOver nennt die Taste „Overnight Oats, 1 Portion, zum Frühstück hinzufügen“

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

## ADDED Requirements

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
