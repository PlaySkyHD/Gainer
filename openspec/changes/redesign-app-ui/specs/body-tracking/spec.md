## MODIFIED Requirements

### Requirement: Schlanker Check-in

Der Check-in SHALL nur Datum, Gewicht, Körperfett, fettfreie Masse, Schlaf und Schritte zeigen. Oben stehen die Datums-Chips „Heute“, „Gestern“ und „Anderer Tag“, darunter das Gewicht mit einer Waagen-Skala ohne Differenzzahl, dann die Kacheln Schlaf und Schritte. Körperfett und fettfreie Masse SHALL unter „Weitere Messwerte“ stehen, eingeklappt, solange beide leer sind. Berechnete Werte MUST NOT gespeichert werden. Kalorien und Makros MUST NOT eingegeben werden; alte Werte bleiben erhalten.

#### Scenario: Neuer Check-in
- **GIVEN** der Nutzer öffnet einen neuen Check-in
- **WHEN** das Sheet erscheint
- **THEN** ist der Chip „Heute“ gewählt, darunter stehen das Gewichtsfeld mit Waagen-Skala, die Kacheln Schlaf und Schritte und eingeklappte „Weitere Messwerte“, ohne Pflichthinweis und ohne Felder für Kalorien oder Makros

#### Scenario: Abgeleitete fettfreie Masse
- **GIVEN** ein Check-in mit 80 kg und 15 % Körperfett ohne fettfreie Masse
- **WHEN** der Nutzer „Heute“ ansieht
- **THEN** zeigt die App „Fettfreie Masse 68 kg (berechnet)“ (FFM = Gewicht × (1 − KF/100), bzw. KF = 100 × (1 − FFM/Gewicht) für den umgekehrten Fall) und speichert den Wert nicht

#### Scenario: Verlauf und Kalender zeigen Körperfett
- **GIVEN** ein Check-in mit 80 kg und gemessenem Körperfett von 15,2 %
- **WHEN** der Nutzer den Verlauf oder die Kalender-Tagesansicht öffnet
- **THEN** zeigt der Verlauf „80 kg · 15,2 % KF“ und die Tagesansicht beide Körperzusammensetzungs-Werte, sofern gesetzt

#### Scenario: Health-Vorbelegung von Körperfett und fettfreier Masse
- **GIVEN** Apple Health liefert für heute 15 % Körperfett und 68 kg fettfreie Masse und der Nutzer bearbeitet beide Felder noch nicht
- **WHEN** er das Check-in-Formular öffnet
- **THEN** sind „Weitere Messwerte“ offen und beide Felder mit der Health-Kennzeichnung vorbelegt
- **AND** gespeicherte Werte haben beim Bearbeiten Vorrang, und eine verspätete Health-Antwort überschreibt keine Eingabe und kein bewusstes Leeren
- **AND** ungültige Health-Proben oder eine fettfreie Masse ab dem Gewicht werden nicht vorbelegt

#### Scenario: Anderer Tag
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Anderer Tag“ und im aufgeklappten Kalender den 30. November tippt
- **THEN** klappt der Kalender zu, der Chip zeigt „Mo., 30. Nov.“ und das Formular zeigt den Check-in dieses Tages

#### Scenario: Waagen-Skala ohne Differenzzahl
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 82,4 eingibt
- **THEN** steht der Zeiger der Skala auf 82,4 und ein hohles Dreieck auf 82,5, ohne Differenzzahl und ohne eigene VoiceOver-Ansage
- **AND** bei einem Tippfehler wie 824 steht der Zeiger am Rand mit einem Pfeil

### Requirement: Schlaf als Zu-Bett- und Aufstehzeit

Schlaf SHALL über „Zu Bett“ und „Aufgestanden“ erfasst und als Dauer in Minuten gespeichert werden. Die Kachel „Schlaf“ zeigt die Dauer mit Herkunft (aus Apple Health, „ohne Uhrzeiten“ oder die Zeiten), ohne Schlaf „Eintragen“; ein Tipp klappt Zu Bett, Aufgestanden und Dauer auf. Leere Zeiten schlagen 23:00 bzw. 7:00 vor. Eine Schlafanalyse der vorangehenden Nacht MUST die Zeiten vorausfüllen. Ohne fremde Schlafdaten MUST manuell erfasster Schlaf nach Apple Health geschrieben werden.

#### Scenario: Schlaf aus Health
- **GIVEN** Apple Health enthält Schlaf von 23:10 bis 6:45
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** zeigt die Kachel „Schlaf“ „7 h 35 min“ mit „aus Apple Health“
- **AND** nach einem Tipp auf die Kachel stehen 23:10 und 6:45 in den Zeilen und die Dauer lautet „7 h 35 min“

#### Scenario: Schlaf über Mitternacht
- **GIVEN** der Nutzer wählt Zu Bett 23:30 und Aufgestanden 7:00
- **WHEN** er speichert
- **THEN** werden 450 Minuten gespeichert

#### Scenario: Gespeicherte Dauer ohne Zeiten
- **GIVEN** ein gespeicherter Check-in hat 438 Minuten Schlaf, aber keine eingetragenen Zeiten
- **WHEN** der Nutzer ihn bearbeitet
- **THEN** zeigt die Kachel „7 h 18 min“ mit „ohne Uhrzeiten“, aufgeklappt zeigen beide Zeiten „Eintragen“, und beim Sichern bleibt die Dauer erhalten

### Requirement: Zieldatum und Verlauf direkt bedienbar

Ein gesetztes Zieldatum SHALL im Ziel-Editor über eine sichtbare rote Zeile „Zieldatum entfernen“ entfernbar sein. Ohne Zieldatum zeigt die Zeile „Optional“; ein Tipp klappt den Kalender mit der Schnellwahl „In 8 Wochen“, „In 12 Wochen“ und „In 16 Wochen“ im Editor auf, ohne zweites Sheet. Das Startdatum MUST vor einem gesetzten Zieldatum liegen. Zeilen im Verlauf SHALL den Check-in ihres Tages öffnen. Sichern SHALL mit Haptik und Ansage bestätigt, Fehler im Editor MUST angesagt werden.

#### Scenario: Zieldatum entfernen
- **GIVEN** der Ziel-Editor hat ein Zieldatum
- **WHEN** der Nutzer „Zieldatum entfernen“ tippt
- **THEN** zeigt die Zeile „Optional“ und nach „Sichern“ hat das Ziel kein Zieldatum

#### Scenario: Zieldatum per Schnellwahl
- **GIVEN** der Ziel-Editor ohne Zieldatum
- **WHEN** der Nutzer „Zieldatum“ und dann „In 8 Wochen“ tippt
- **THEN** steht das Datum in acht Wochen in der Zeile, die Zusammenfassung oben nennt „8 Wochen“ und es ist kein zweites Sheet offen

#### Scenario: Verlaufszeile antippen
- **GIVEN** der Verlauf zeigt einen Check-in von vor drei Tagen
- **WHEN** der Nutzer die Zeile antippt
- **THEN** öffnet sich der Check-in-Editor dieses Tages mit seinem Gewicht

#### Scenario: Check-in sichern
- **GIVEN** der Check-in-Editor mit gültigem Gewicht
- **WHEN** der Nutzer „Sichern“ tippt und das Speichern gelingt
- **THEN** schließt das Sheet, die Bestätigung „Check-in gesichert“ erscheint und das Gerät gibt eine leichte Haptik

### Requirement: Gewicht in der Kontoeinheit

Gewichte im Körper-Tab, in der Gewichtskarte, im Kalender und in der Health-Prüfung SHALL in der Gewichtseinheit des Kontos (kg oder lbs) erscheinen, mit höchstens einer Nachkommastelle ohne überflüssige Null. Gespeichert wird weiterhin in kg. Der Check-in- und Ziel-Editor SHALL in der Kontoeinheit arbeiten; die Einheit wird nur unter „Persönliche Daten“ gewählt.

#### Scenario: Konto in lbs
- **GIVEN** die Kontoeinheit ist lbs und ein Check-in hat 80 kg
- **WHEN** der Nutzer den Körper-Tab öffnet
- **THEN** zeigen Heute-Zeile und Verlauf „176,4 lbs“ und nirgends „kg“

#### Scenario: Ganze Zahl
- **GIVEN** die Kontoeinheit ist kg und das Ziel ist 82 kg
- **WHEN** der Körper-Tab das Ziel zeigt
- **THEN** steht dort „82 kg“, nicht „82,0 kg“

## ADDED Requirements

### Requirement: Gewichtsfeld sofort tippbereit

Ein neuer Check-in ohne Gewicht aus Apple Health SHALL nach der Antwort von Health das Gewichtsfeld fokussieren und die Zahlentastatur öffnen; beim Bearbeiten, nach einem Datumswechsel, einer Berührung des Sheets und unter VoiceOver nicht. Das Gewicht ist eine 64-pt-Anzeige, leer mit dem jüngsten Check-in der letzten 30 Tage als Platzhalter („82,5“); die Kopfzeile nennt ihn mit Tag. „Gewicht ist erforderlich.“ MUST erst nach einem Speicherversuch erscheinen und bei einer Eingabe verschwinden.

#### Scenario: Gewicht sofort tippbereit
- **GIVEN** Apple Health liefert für heute kein Gewicht, der Check-in von gestern hatte 82,5 kg
- **WHEN** der Nutzer morgens einen neuen Check-in öffnet
- **THEN** hat das Gewichtsfeld den Fokus, die Zahlentastatur ist offen, das Feld zeigt den Platzhalter „82,5“ und die Kopfzeile „zuletzt 82,5 kg · gestern“

#### Scenario: Speichern ohne Gewicht
- **GIVEN** ein neuer Check-in ohne Gewicht
- **WHEN** der Nutzer „Sichern“ tippt
- **THEN** erscheint „Gewicht ist erforderlich.“ am Gewicht und verschwindet, sobald er ein Gewicht eingibt

### Requirement: Erklärung und Aktualität im Check-in

Die fettfreie Masse SHALL eine einzeilige Erklärung tragen („Fettfreie Masse: alles außer Fett, nicht die Muskelmasse der Waage.“). Nach einem Sync SHALL der sichtbare Check-in-Tab Gewichtskarte und Verlauf neu laden, ein verdeckter beim nächsten Anzeigen.

#### Scenario: Sync während der Check-in-Tab offen ist
- **GIVEN** der Check-in-Tab ist sichtbar und ein Sync bringt einen neueren Check-in
- **WHEN** der Sync endet
- **THEN** zeigen Gewichtskarte und Verlauf den neuen Check-in, ohne dass der Nutzer den Tab wechselt

### Requirement: Rückfrage bei Ausreißern

Weicht ein Gewicht um mehr als 10 % vom Platzhalter-Vorwert ab, MUST „Sichern“ nicht speichern, sondern unter der Waagen-Skala „Deutlich anders als zuletzt (82,5 kg)“ in Warnfarbe mit Warnsymbol zeigen und ansagen. Führt eine Kommaverschiebung (÷ 10 oder × 10) auf höchstens 10 % an den Vorwert, SHALL „82,4 kg meinen?“ den Wert nur ins Feld übernehmen; „824 kg ist richtig“ bestätigt und sichert. Beide sind tonale Tasten. Ein weiteres „Sichern“ MUST den Hinweis mit Warn-Haptik erneut ansagen.

#### Scenario: Ausreißer bestätigen
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 824 eingibt und zweimal „Sichern“ tippt
- **THEN** ist nichts gespeichert, und am Feld stehen „Deutlich anders als zuletzt (82,5 kg)“, „82,4 kg meinen?“ und „824 kg ist richtig“

#### Scenario: Ausreißer ausdrücklich übernehmen
- **GIVEN** am Feld steht der Hinweis zu 824 kg mit „824 kg ist richtig“
- **WHEN** der Nutzer „824 kg ist richtig“ tippt
- **THEN** speichert die App 824 kg

#### Scenario: Kommaverschiebung übernehmen
- **GIVEN** am Feld steht der Hinweis zu 824 kg mit „82,4 kg meinen?“
- **WHEN** der Nutzer „82,4 kg meinen?“ tippt
- **THEN** steht 82,4 im Feld, der Hinweis ist weg und es ist noch nichts gespeichert

#### Scenario: Keine passende Kommaverschiebung
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 28,2 eingibt und „Sichern“ tippt
- **THEN** erscheint nur „28,2 kg ist richtig“ ohne Vorschlag, weil weder 2,82 noch 282 in die Nähe von 82,5 kg führen

#### Scenario: Änderung hebt den Hinweis auf
- **GIVEN** am Feld steht der Hinweis zu 824 kg
- **WHEN** der Nutzer den Wert im Feld ändert
- **THEN** verschwindet der Hinweis

### Requirement: Körperziel-Editor mit Zusammenfassung

Der Ziel-Editor SHALL für Aufbau und Abnehmen oben Start- und Zielgewicht als „84 → 78 kg“ mit der Differenz („−6 kg“) und, bei gesetztem Zieldatum, dem Zeitraum in Wochen zeigen; alle Werte sind reine Eingaben, keine Prognose. Die Zielarten MUST überall gleich heißen: „Aufbau“, „Halten“, „Abnehmen“ (Editor, Karte im Check-in-Tab und Verlauf). Der Editor hat keine eigene Einheitenwahl; Gewichte stehen in der Kontoeinheit aus „Persönliche Daten“.

#### Scenario: Ziel anlegen
- **GIVEN** der Nutzer öffnet das Körperziel, wählt „Abnehmen“ und gibt 84 kg Start- und 78 kg Zielgewicht ein
- **WHEN** er „In 12 Wochen“ als Zieldatum wählt
- **THEN** zeigt die Zusammenfassung „84 → 78 kg“, „−6 kg“ und „12 Wochen“

#### Scenario: Gleiche Namen
- **GIVEN** ein aktives Ziel der Art `Cut`
- **WHEN** der Nutzer den Check-in-Tab und den Editor öffnet
- **THEN** heißt die Zielart an beiden Stellen „Abnehmen“

### Requirement: Halten-Ziel im Editor

Für „Halten“ SHALL der Editor oben nur „Halten bei 82,4 kg“ zeigen, ohne Pfeil und Differenz, und nur das gehaltene Gewicht („Halten bei“) abfragen; es wird als Start- und Zielgewicht gesichert. Ein geöffnetes Halten-Ziel mit unverändertem Haltegewicht MUST sein gespeichertes Startgewicht behalten. Die Karte im Check-in-Tab und der Verlauf SHALL ein Halten-Ziel als „Halten · 82,4 kg“ ohne Pfeil zeigen.

#### Scenario: Wechsel zu Halten
- **GIVEN** ein aktives Ziel Abnehmen 84 → 78 kg und ein Check-in von gestern mit 82,4 kg
- **WHEN** der Nutzer im Editor „Halten“ wählt
- **THEN** zeigt die Zusammenfassung „Halten bei 82,4 kg“ ohne „−6 kg“, und das Formular zeigt nur die Zeile „Halten bei“ mit 82,4 kg und „Gewicht von gestern übernommen“

#### Scenario: Zurück zu Abnehmen
- **GIVEN** der Editor zeigt nach dem Wechsel von Abnehmen 84 → 78 kg „Halten bei 82,4 kg“
- **WHEN** der Nutzer wieder „Abnehmen“ wählt
- **THEN** zeigt die Zusammenfassung wieder „84 → 78 kg“

#### Scenario: Halten-Ziel unverändert sichern
- **GIVEN** ein gespeichertes Halten-Ziel mit 83 kg Start- und 82 kg Zielgewicht
- **WHEN** der Nutzer es öffnet und ohne Änderung des Haltegewichts sichert
- **THEN** bleibt das Startgewicht 83 kg

#### Scenario: Halten auf der Karte
- **GIVEN** ein aktives Halten-Ziel bei 82,4 kg
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** zeigt die Karte „Halten · 82,4 kg“ ohne Pfeil

### Requirement: Hinweis bei unpassender Zielrichtung

Liegt bei „Aufbau“ das Ziel nicht über bzw. bei „Abnehmen“ nicht unter dem Start, SHALL die Zusammenfassung statt der Differenz einen Hinweis in Warnfarbe zeigen: „Aufbau braucht ein Ziel über dem Start“, „Abnehmen braucht ein Ziel unter dem Start“ oder bei gleichem Gewicht „Ziel gleich Start: dafür „Halten“ wählen“. „Sichern“ MUST möglich bleiben, weil Server, App und MCP die Richtung nicht prüfen.

#### Scenario: Abnehmen mit höherem Ziel
- **GIVEN** Abnehmen mit Start 84 kg
- **WHEN** der Nutzer 86 kg als Ziel eingibt
- **THEN** steht statt der Differenz „Abnehmen braucht ein Ziel unter dem Start“ in Warnfarbe, und „Sichern“ bleibt aktiv

#### Scenario: Ziel gleich Start
- **GIVEN** Aufbau mit Start 80 kg
- **WHEN** der Nutzer 80 kg als Ziel eingibt
- **THEN** steht statt der Differenz „Ziel gleich Start: dafür „Halten“ wählen“ in Warnfarbe

### Requirement: Startgewicht aus dem letzten Check-in

Ohne aktives Ziel SHALL der Editor das Gewicht eines Check-ins, der jünger als 7 Tage ist, vorbelegen: beim ersten Ziel, das bei „Halten“ beginnt, als gehaltenes Gewicht, nach einem Wechsel zu Aufbau oder Abnehmen als Startgewicht. Nach einem Wechsel der Zielart bietet die Aktionszeile „Ab heute mit 82,4 kg starten“ am Ende der Gewichtsgruppe an, Startdatum und Startgewicht neu zu setzen. Sie ändert nichts ohne Tipp und entfernt ein Zieldatum, das danach nicht mehr nach dem Start läge.

#### Scenario: Startgewicht aus dem Check-in
- **GIVEN** der Nutzer hat kein aktives Ziel und vor drei Tagen 84 kg eingetragen
- **WHEN** er das Körperziel öffnet und „Abnehmen“ wählt
- **THEN** ist das Startgewicht mit 84 kg vorbelegt

#### Scenario: Erstes Ziel beginnt bei Halten
- **GIVEN** der Nutzer hat kein aktives Ziel und vor drei Tagen 84 kg eingetragen
- **WHEN** er das Körperziel öffnet
- **THEN** ist „Halten“ gewählt und „Halten bei“ mit 84 kg vorbelegt

#### Scenario: Neue Phase ab heute
- **GIVEN** ein aktives Ziel „Aufbau“ seit März und ein Check-in von heute mit 82,4 kg
- **WHEN** der Nutzer die Zielart auf „Abnehmen“ wechselt und in der Gruppe „Gewicht“ „Ab heute mit 82,4 kg starten“ tippt
- **THEN** sind Startdatum heute und Startgewicht 82,4 kg gesetzt

#### Scenario: Halten ab heute
- **GIVEN** ein aktives Ziel „Abnehmen“ seit März und ein Check-in von heute mit 82,4 kg
- **WHEN** der Nutzer die Zielart auf „Halten“ wechselt und „Ab heute mit 82,4 kg starten“ tippt
- **THEN** sind Startdatum heute sowie Startgewicht und gehaltenes Gewicht 82,4 kg gesetzt

### Requirement: Check-in eintragen als Hauptaktion

Gibt es heute noch keinen Check-in, SHALL der Check-in-Tab oben in „Heute“ die Signaltaste „Check-in eintragen“ zeigen. Sie öffnet das Formular von heute mit Fokus im Gewicht; ein heute gemessener Ruhewert steht darunter als „wartet auf Check-in“. Mit einem Check-in von heute MUST die Signaltaste entfallen. Das „+“ in der Kopfzeile bleibt in beiden Fällen.

#### Scenario: Morgens ohne Check-in
- **GIVEN** der letzte Check-in ist von gestern
- **WHEN** der Nutzer morgens den Check-in-Tab öffnet
- **THEN** steht unter „Heute“ die Signaltaste „Check-in eintragen“, und „+“ steht in der Kopfzeile

#### Scenario: Nach dem heutigen Check-in
- **GIVEN** unter „Heute“ steht „Check-in eintragen“
- **WHEN** der Nutzer den heutigen Check-in sichert
- **THEN** entfällt die Signaltaste, und „Heute“ zeigt Schritte, Schlaf und „Check-in bearbeiten“
