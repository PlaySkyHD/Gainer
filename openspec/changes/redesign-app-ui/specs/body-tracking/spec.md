## MODIFIED Requirements

### Requirement: Schlanker Check-in

Der Check-in SHALL nur Datum, Gewicht, Körperfett, fettfreie Masse, Schlaf und Schritte zeigen. Datum und Gewicht stehen zusammen oben. Körperfett und fettfreie Masse SHALL unter „Weitere Messwerte“ stehen: eingeklappt, solange beide leer sind, sonst offen; eingeklappt zeigt die Zeile die vorhandenen Werte. Die fettfreie Masse trägt eine einzeilige Erklärung („Alles außer Fett, nicht die Muskelmasse deiner Waage.“). Der Hinweis auf ein fehlendes Gewicht MUST erst nach einem Speicherversuch erscheinen und verschwinden, sobald sich die Eingabe ändert. Ein neuer Check-in ohne Gewicht aus Apple Health SHALL das Gewichtsfeld fokussieren und die Zahlentastatur öffnen, sobald Health geantwortet hat; beim Bearbeiten, nach einem Datumswechsel, nach einer Berührung des Sheets und unter VoiceOver nicht. Das leere Gewichtsfeld zeigt den jüngsten Check-in der letzten 30 Tage als Platzhalter („zuletzt 82,5“). Weicht ein eingegebenes Gewicht um mehr als 10 % davon ab, MUST „Sichern“ zuerst nicht speichern, sondern am Feld „Deutlich anders als zuletzt (82,5 kg). Zum Übernehmen erneut „Sichern“ tippen.“ zeigen und ansagen; ein zweites „Sichern“ frühestens nach 600 ms übernimmt den Wert, jede Änderung im Feld setzt die Rückfrage zurück. Nach einem Sync lädt der sichtbare Check-in-Tab Gewichtskarte und Verlauf neu, ein verdeckter beim nächsten Anzeigen. Berechnete Werte MUST NOT gespeichert werden. Kalorien, Protein, Kohlenhydrate und Fett MUST NOT mehr eingegeben werden; vorhandene Werte alter Check-ins bleiben beim Speichern erhalten.

#### Scenario: Neuer Check-in
- **GIVEN** der Nutzer öffnet einen neuen Check-in
- **WHEN** das Sheet erscheint
- **THEN** gibt es Felder für Gewicht und Schlaf, eine Anzeige für Schritte, eingeklappte „Weitere Messwerte“, keinen Pflichthinweis und keine Felder für Kalorien oder Makros

#### Scenario: Speichern ohne Gewicht
- **GIVEN** ein neuer Check-in ohne Gewicht
- **WHEN** der Nutzer „Sichern“ tippt
- **THEN** erscheint „Gewicht ist erforderlich.“ am Gewicht und verschwindet, sobald er ein Gewicht eingibt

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

### Requirement: Schlaf als Zu-Bett- und Aufstehzeit

Schlaf SHALL über „Zu Bett“ und „Aufgestanden“ erfasst und als Dauer in Minuten gespeichert werden; beide Zeiten und die Dauer stehen in einer Gruppe. Leere Zeiten zeigen „Eintragen“; ein Tipp öffnet die Uhrzeit mit dem gekennzeichneten Vorschlag 23:00 bzw. 7:00, gesetzt wird erst die gewählte Zeit. Die Dauer SHALL ihre Herkunft zeigen: aus den Zeiten berechnet, „Ohne Uhrzeiten gespeichert“ oder aus Apple Health. Eine vorhandene Schlafanalyse der vorangehenden Nacht MUST die Zeiten vorausfüllen. Ohne fremde Schlafdaten MUST manuell erfasster Schlaf nach Apple Health geschrieben werden.

#### Scenario: Schlaf aus Health
- **GIVEN** Apple Health enthält Schlaf von 23:10 bis 6:45
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** stehen 23:10 und 6:45 in den Zeilen und die Dauer lautet „7 h 35 min“

#### Scenario: Schlaf über Mitternacht
- **GIVEN** der Nutzer wählt Zu Bett 23:30 und Aufgestanden 7:00
- **WHEN** er speichert
- **THEN** werden 450 Minuten gespeichert

#### Scenario: Gespeicherte Dauer ohne Zeiten
- **GIVEN** ein Check-in hat 438 Minuten Schlaf, aber keine Zeiten
- **WHEN** der Nutzer ihn öffnet
- **THEN** zeigen beide Zeiten „Eintragen“ und die Dauer „7 h 18 min“ mit „Ohne Uhrzeiten gespeichert“; beim Sichern bleibt die Dauer erhalten

### Requirement: Zieldatum und Verlauf direkt bedienbar

Ein gesetztes Zieldatum SHALL im Ziel-Editor über eine sichtbare rote Zeile „Zieldatum entfernen“ entfernbar sein, nicht nur über langes Drücken. Ohne Zieldatum zeigt die Zeile „Optional“; ein Tipp klappt den Kalender mit der Schnellwahl „In 8 Wochen“, „In 12 Wochen“ und „In 16 Wochen“ im Editor auf, ohne zweites Sheet. Das Startdatum MUST vor einem gesetzten Zieldatum liegen. Zeilen im Verlauf SHALL den Check-in ihres Tages öffnen. Erfolgreiches Sichern von Check-in oder Ziel SHALL mit Haptik und Ansage bestätigt werden; Fehler im Editor MUST angesagt werden.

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
- **THEN** schließt das Sheet, eine Pille „Check-in gesichert“ erscheint und das Gerät gibt eine leichte Haptik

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

#### Scenario: Gewicht sofort tippbereit
- **GIVEN** Apple Health liefert für heute kein Gewicht, der letzte Check-in vor zwei Tagen hatte 82,5 kg
- **WHEN** der Nutzer morgens einen neuen Check-in öffnet
- **THEN** hat das Gewichtsfeld den Fokus, die Zahlentastatur ist offen und das Feld zeigt „zuletzt 82,5“

#### Scenario: Ausreißer bestätigen
- **GIVEN** der letzte Check-in hatte 82,5 kg
- **WHEN** der Nutzer 28,2 eingibt und „Sichern“ tippt
- **THEN** speichert die App nicht, sondern zeigt „Deutlich anders als zuletzt (82,5 kg). Zum Übernehmen erneut „Sichern“ tippen.“; erst ein zweites „Sichern“ speichert 28,2 kg

## ADDED Requirements

### Requirement: Körperziel-Editor mit Zusammenfassung

Der Ziel-Editor SHALL oben Start- und Zielgewicht als „84 → 78 kg“ mit der Differenz („−6 kg“) und, bei gesetztem Zieldatum, dem Zeitraum in Wochen zeigen; beides sind reine Differenzen der Eingaben, keine Prognose. Die Zielarten MUST überall gleich heißen: „Aufbau“, „Halten“, „Abnehmen“ (Editor, Karte im Check-in-Tab und Verlauf). Der Editor hat keine eigene Einheitenwahl; Gewichte stehen in der Kontoeinheit aus „Persönliche Daten“.

#### Scenario: Ziel anlegen
- **GIVEN** der Nutzer öffnet das Körperziel und gibt 84 kg Start- und 78 kg Zielgewicht ein
- **WHEN** er „In 12 Wochen“ als Zieldatum wählt
- **THEN** zeigt die Zusammenfassung „84 → 78 kg“, „−6 kg“ und „12 Wochen“

#### Scenario: Gleiche Namen
- **GIVEN** ein aktives Ziel der Art `Cut`
- **WHEN** der Nutzer den Check-in-Tab und den Editor öffnet
- **THEN** heißt die Zielart an beiden Stellen „Abnehmen“

### Requirement: Startgewicht aus dem letzten Check-in

Ohne aktives Ziel SHALL der Editor das Gewicht eines Check-ins, der jünger als 7 Tage ist, als Startgewicht vorbelegen. Nach einem Wechsel der Zielart bietet die Aktionszeile „Ab heute starten“ mit diesem Gewicht an, Startdatum und Startgewicht neu zu setzen; sie ändert nichts ohne Tipp und entfernt ein Zieldatum, das danach nicht mehr nach dem Start läge.

#### Scenario: Startgewicht aus dem Check-in
- **GIVEN** der Nutzer hat kein aktives Ziel und vor drei Tagen 84 kg eingetragen
- **WHEN** er das Körperziel öffnet
- **THEN** ist das Startgewicht mit 84 kg vorbelegt

#### Scenario: Neue Phase ab heute
- **GIVEN** ein aktives Ziel „Aufbau“ seit März und ein Check-in von heute mit 82,4 kg
- **WHEN** der Nutzer die Zielart auf „Abnehmen“ wechselt und „Ab heute starten · 82,4 kg“ tippt
- **THEN** sind Startdatum heute und Startgewicht 82,4 kg gesetzt
