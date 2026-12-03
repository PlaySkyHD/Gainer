## MODIFIED Requirements

### Requirement: Mehrere hinzufügen

Langes Drücken auf „+“ im Kopf einer Mahlzeit oder auf das Plus der Ernährung SHALL „Mehrere hinzufügen“ anbieten; VoiceOver SHALL die Aktion am „+“ einer Mahlzeit finden. Ein Schalter „Mehrere hinzufügen“ am Ende der Startseite SHALL den Modus ein- und ausschalten. In diesem Modus SHALL das Sheet nach jedem erfolgreichen Eintrag offen bleiben, zur Seite zurückkehren, von der das Lebensmittel kam, die Suche leeren und den Eintrag bestätigen. „Fertig“ im Kopf SHALL das Sheet schließen.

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

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld „Lebensmittel oder Marke“ mit Barcode-Knopf, dann gleich breite Schnellaktionen „Barcode“, „KI-Schätzung“, „Etikett scannen“ und „Manuell“. Es folgen der Titel „Zuletzt verwendet“, ruhige Zeilen „Gespeicherte Gerichte“ und „Salz“ und zuletzt „Mehrere hinzufügen“. Speisen stehen in 600, Aktionen und Verweise in 500. Eine Unterseite SHALL oben beginnen, auch wenn die Startseite gescrollt war.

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

Der Mengenschritt SHALL unter Kalorien und Protein die Makros der gewählten Menge zeigen: Protein, Kohlenhydrate und Fett in fester Reihenfolge, jedes mit Farbmarke (8 × 8 pt) vor Name und Gramm, nur Makros, die das Lebensmittel kennt. Die Farbe MUST NOT allein informieren; Name und Wert stehen immer als Text. VoiceOver SHALL die Zeile als ein Element ohne die Marken lesen. Ändert der Nutzer die Menge, folgen die Werte.

#### Scenario: Skyr für die Snacks
- **GIVEN** „Skyr natur“ hat je 100 g 10 g Protein, 20 g Kohlenhydrate und 5 g Fett
- **WHEN** der Nutzer ihn mit 250 g im Mengenschritt öffnet
- **THEN** stehen „Protein 25 g“, „Kohlenhydrate 50 g“ und „Fett 12,5 g“ je mit Farbmarke, und VoiceOver liest „Makros dieser Menge: Protein 25 Gramm, Kohlenhydrate 50 Gramm, Fett 12,5 Gramm“

#### Scenario: Nur bekannte Makros
- **GIVEN** ein Lebensmittel kennt nur Kohlenhydrate
- **WHEN** der Mengenschritt öffnet
- **THEN** steht nur „Kohlenhydrate“ mit Farbmarke in der Zeile
