## ADDED Requirements

### Requirement: Ziel-Fortschritt

Mit aktivem Körperziel SHALL die App den Ziel-Fortschritt nach `body-goal-progress-v1` genau wie der Server rechnen (`contracts/fixtures/body-goal-progress.json`) und zeigen: Rest zum Ziel, geschafften Anteil als Nebenskala ohne Signal, Bewertung mit Symbol und Wort und darunter den „Trend seit Zielbeginn“, mit Zieldatum auch die nötige Rate. Er steht im Check-in unter „Körperziel“ und im Gewichtspanel der Übersicht, in der Kontoeinheit. VoiceOver MUST ihn als ein Element lesen.

#### Scenario: Gleiche Rechnung wie der Server
- **GIVEN** ein beliebiger Fall der gemeinsamen Fixture
- **WHEN** die App den Fortschritt für dessen Ziel, Gewichte und Tag rechnet
- **THEN** stimmen Status, aktuelles Gewicht und Datum, Rest, Abstand, Anteil, Trend, nötige Rate und Messpunkte mit dem erwarteten Ergebnis überein

#### Scenario: Auf Kurs mit Zieldatum
- **GIVEN** Abnehmen 84 → 78 kg ab 1. Oktober bis 1. Februar und Check-ins alle vier Tage bis 82,4 kg heute
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter „Körperziel“ „noch 4,4 kg bis 78 kg“, „26 % geschafft“, ein Häkchen mit „auf Kurs“ und „Trend seit Zielbeginn −0,29 kg/Woche · nötig −0,51 kg/Woche“

#### Scenario: Zu langsam ohne Zieldatum
- **GIVEN** Abnehmen ohne Zieldatum mit einem Trend von −0,02 kg je Woche
- **WHEN** der Fortschritt erscheint
- **THEN** steht ein Warndreieck mit „kaum Bewegung“ und „Trend seit Zielbeginn −0,02 kg/Woche“

#### Scenario: Ziel erreicht
- **GIVEN** das aktuelle Gewicht liegt unter dem Zielgewicht von 78 kg
- **WHEN** der Fortschritt erscheint
- **THEN** steht „Ziel 78 kg erreicht“ mit voller Skala ohne Signal, „100 % geschafft“ und Haken-Quadrat mit „Ziel erreicht“

#### Scenario: Halten
- **GIVEN** Halten bei 82 kg, aktuell 82,4 kg und stabil
- **WHEN** der Fortschritt erscheint
- **THEN** steht „0,4 kg über 82 kg“ mit Häkchen und „stabil“, ohne Skala und ohne Anteil

#### Scenario: Zu wenig Messungen
- **GIVEN** seit Zielbeginn gibt es zwei Messungen
- **WHEN** der Fortschritt erscheint
- **THEN** stehen Rest und Anteil, „zu wenig Messungen“ ohne Symbol und „Bewertung ab 3 Messungen seit Zielbeginn“

#### Scenario: Kein Gewicht in 30 Tagen
- **GIVEN** die letzte Messung ist älter als 30 Tage
- **WHEN** der Fortschritt erscheint
- **THEN** steht nur „Kein Gewicht in den letzten 30 Tagen“

#### Scenario: VoiceOver und Kontoeinheit
- **GIVEN** die Kontoeinheit ist lbs und das Ziel ist auf Kurs
- **WHEN** VoiceOver den Fortschritt liest
- **THEN** hört der Nutzer ein Element „Körperziel: noch 9,7 Pfund bis 172 Pfund, 26 Prozent geschafft, auf Kurs“

#### Scenario: Einheit bricht nicht allein um
- **GIVEN** die Textgröße ist 200 % und das Ziel ist auf Kurs
- **WHEN** „noch 4,4 kg bis 78 kg“ über zwei Zeilen läuft
- **THEN** stehen „4,4 kg“, „78 kg“ und „26 % geschafft“ jeweils mit ihrer Einheit in einer Zeile

## MODIFIED Requirements

### Requirement: Check-in eintragen als Hauptaktion

Der Check-in-Tab SHALL ganz oben den Zustand von heute zeigen, erst darunter den Verlauf. Ohne Check-in von heute: Panel „Heute noch nicht gewogen“, „zuletzt 82,5 kg · gestern“ und Signaltaste „Check-in eintragen“; ein heute gemessener Ruhewert steht darunter als „wartet auf Check-in“. Mit Check-in MUST die Signaltaste entfallen: Das Gewichtspanel trägt als Kopfzeile „Heute erfasst“ mit Haken-Quadrat und tonaler Taste „Bearbeiten“, das Gewicht steht nur einmal. Das „+“ oben bleibt.

#### Scenario: Morgens ohne Check-in
- **GIVEN** der letzte Check-in ist von gestern mit 82,5 kg
- **WHEN** der Nutzer morgens den Check-in-Tab öffnet
- **THEN** steht ganz oben „Heute noch nicht gewogen“ mit „zuletzt 82,5 kg · gestern“ und der Signaltaste „Check-in eintragen“ als erstem bedienbarem Element des Inhalts, und „+“ steht in der Kopfzeile

#### Scenario: Nach dem heutigen Check-in
- **GIVEN** oben steht „Heute noch nicht gewogen“
- **WHEN** der Nutzer den heutigen Check-in mit 82,4 kg sichert
- **THEN** entfällt die Signaltaste und das Panel darüber, das Gewichtspanel zeigt oben „Heute erfasst“ mit „Bearbeiten“, darunter 82,4 kg ein einziges Mal, und „Heute“ darunter zeigt Schritte und Schlaf

#### Scenario: Wartender Ruhewert
- **GIVEN** heute wurde vor dem Check-in Ruhepuls und HRV gemessen
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter dem Panel „Ruhepuls und HRV“ mit „wartet auf Check-in“

#### Scenario: VoiceOver nach dem Check-in
- **GIVEN** der Check-in von heute mit 82,4 kg ist gesichert
- **WHEN** VoiceOver das Gewichtspanel liest
- **THEN** hört der Nutzer „Heute erfasst, 82,4 Kilogramm“ und danach die Taste „Bearbeiten“, das Gewicht aber nicht noch einmal

### Requirement: Körperziel-Editor mit Zusammenfassung

Der Ziel-Editor SHALL für Aufbau und Abnehmen oben „84 → 78 kg“ mit der Differenz („−6 kg“), mit Zieldatum den Zeitraum in Wochen und aus dem Ziel-Fortschritt des Entwurfs den Rest („noch 4,4 kg“) und die nötige Rate zeigen; keine Prognose. Die Zielarten MUST überall gleich heißen: „Aufbau“, „Halten“, „Abnehmen“ (Editor, Karte im Check-in-Tab und Verlauf). Der Editor hat keine eigene Einheitenwahl; Gewichte stehen in der Kontoeinheit aus „Persönliche Daten“.

#### Scenario: Ziel anlegen
- **GIVEN** der Nutzer öffnet das Körperziel, wählt „Abnehmen“ und gibt 84 kg Start- und 78 kg Zielgewicht ein
- **WHEN** er „In 12 Wochen“ als Zieldatum wählt
- **THEN** zeigt die Zusammenfassung „84 → 78 kg“, „−6 kg“ und „12 Wochen“

#### Scenario: Gleiche Namen
- **GIVEN** ein aktives Ziel der Art `Cut`
- **WHEN** der Nutzer den Check-in-Tab und den Editor öffnet
- **THEN** heißt die Zielart an beiden Stellen „Abnehmen“

#### Scenario: Rest und nötige Rate
- **GIVEN** das aktuelle Gewicht ist 82,4 kg, und der Entwurf lautet Abnehmen 84 → 78 kg mit Zieldatum
- **WHEN** der Editor die Zusammenfassung zeigt
- **THEN** stehen darunter zusätzlich „noch 4,4 kg“ und die nötige Rate je Woche; bei „Halten“, unpassender Richtung oder ohne Gewicht in 30 Tagen entfallen beide
