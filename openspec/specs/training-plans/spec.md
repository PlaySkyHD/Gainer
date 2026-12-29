# training-plans Specification

## Purpose
Wiederverwendbare Trainingspläne: anlegen, bearbeiten, duplizieren, ein Training aus einem Plan starten und ein Training als Plan speichern.

## Requirements

### Requirement: Trainingspläne verwalten

Der Nutzer SHALL eigene Pläne mit Name, Notiz, Vorwertquelle und geordneten Einträgen anlegen, bearbeiten, umordnen und archivieren können. Unter dem Titel „Pläne“ stehen sie in seiner Reihenfolge als Inhaltszeilen (Name 600), „Neuer Plan“ als Zeilenaktion 500 am Ende; archivierte fehlen. Der Plan, der wie in `get_training_today` als Nächstes dran ist, trägt rechts die Kennung „ALS NÄCHSTES“ ohne Signal, ab Textgröße 1,5 im Untertitel.

#### Scenario: Plan anlegen
- **GIVEN** ein Nutzer mit Basis- und eigenen Übungen
- **WHEN** er einen Plan „Push“ mit Bankdrücken und Schulterdrücken speichert
- **THEN** erhält der Plan eine stabile ID, erscheint am Ende der Planliste und ist nur für ihn sichtbar

#### Scenario: Ungültiger Plan
- **GIVEN** ein Plan ohne Namen
- **WHEN** der Nutzer speichert
- **THEN** wird das Speichern mit einem Feldfehler abgelehnt und der vorherige Stand bleibt erhalten

#### Scenario: Fremder Plan
- **GIVEN** Nutzer A kennt die Plan-ID von Nutzer B
- **WHEN** Nutzer A den Plan lesen, ändern oder daraus starten will
- **THEN** lehnt das Backend die Operation ohne Offenlegung von Inhalten ab

#### Scenario: Nächster Plan gekennzeichnet
- **GIVEN** der Zyklus Pull · Push, heute ist Pull geplant und noch offen
- **WHEN** der Nutzer im Trainings-Tab „Pläne“ öffnet
- **THEN** trägt die Zeile „Pull“ die Kennung „ALS NÄCHSTES“, „Push“ nicht, und an einem Ruhetag trägt sie der nächste geplante Plan

#### Scenario: Planliste bei großer Schrift
- **GIVEN** Textgröße 2 auf einem 320 pt breiten Gerät
- **WHEN** die Planliste mit einem langen Plannamen angezeigt wird
- **THEN** steht „Als Nächstes“ im Untertitel der Zeile, kein Name wird abgeschnitten und nichts läuft über

### Requirement: Planeinträge

Ein Planeintrag SHALL aus Übung, Anzahl Aufwärmsätze (0–20, Standard 0), Anzahl Arbeitssätze (0–50, Standard 3), Notiz und optionaler Superset-ID bestehen. Je Eintrag MUST mindestens ein und höchstens 50 Sätze insgesamt vorhanden sein. Supersets werden wie im Training über benachbarte Einträge mit gleicher ID gebildet.

#### Scenario: Neuer Eintrag mit Standardwerten
- **GIVEN** ein Plan im Editor
- **WHEN** der Nutzer „Seitheben“ hinzufügt, ohne Werte zu ändern
- **THEN** besitzt der Eintrag 0 Aufwärmsätze und 3 Arbeitssätze

#### Scenario: Eintrag ohne Sätze
- **GIVEN** ein Eintrag mit 0 Aufwärm- und 0 Arbeitssätzen
- **WHEN** der Nutzer den Plan speichert
- **THEN** wird das Speichern mit einem Feldfehler am Eintrag abgelehnt

### Requirement: Wiederholungsziel im Planeintrag

Ein Planeintrag SHALL ein optionales Wiederholungsziel von–bis haben (1–100, von höchstens gleich bis), das beim Einschalten mit 6–12 beginnt. Der Planeditor MUST es in der Unterzeile nennen. Übungen auf Zeit oder Strecke MUST kein Ziel anbieten. Duplizieren, Ersetzen und Überschreiben durch „Als Plan speichern“ MUST das Ziel behalten.

#### Scenario: Ziel setzen
- **GIVEN** ein Planeintrag mit 5 Arbeitssätzen und 2 Aufwärmsätzen ohne Ziel
- **WHEN** der Nutzer „Wiederholungsziel“ einschaltet, 8 bis 10 einstellt und den Plan sichert
- **THEN** zeigt der Planeditor „5 Sätze · 2 Aufwärmsätze · Ziel 8–10 Wdh.“

#### Scenario: Gleiche Grenzen
- **WHEN** „Von“ und „Bis“ auf 8 stehen
- **THEN** zeigt der Planeditor „Ziel 8 Wdh.“, und die Plustaste von „Von“ sowie die Minustaste von „Bis“ sind deaktiviert

#### Scenario: Überschreiben durch ein Training
- **GIVEN** ein Plan mit Bankdrücken und Ziel 8–10
- **WHEN** der Nutzer ein Training daraus über „Als Plan speichern“ und „Überschreiben“ sichert
- **THEN** behält Bankdrücken das Ziel 8–10; ein neuer Plan aus dem Training hat kein Ziel

### Requirement: Wiederholungsziel im Sync

Fehlt bei einem gesendeten Planeintrag das Wiederholungsziel, MUST der Server das gespeicherte Ziel des Eintrags mit derselben ID behalten; „kein Ziel“ sendet die App ausdrücklich. Von und bis MUST beim Zusammenführen als ein Wert gelten. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Ältere App ändert den Plan
- **GIVEN** ein Eintrag mit Ziel 8–10
- **WHEN** eine ältere App denselben Eintrag mit 4 statt 3 Sätzen ohne das Feld speichert
- **THEN** hat der Eintrag 4 Sätze und weiter das Ziel 8–10

#### Scenario: Ziel ausschalten
- **GIVEN** ein Eintrag mit Ziel 8–10
- **WHEN** der Nutzer das Ziel in der aktuellen App ausschaltet und sichert
- **THEN** hat der Eintrag nach dem Sync auf allen Geräten kein Ziel

#### Scenario: Ungültige Grenzen
- **WHEN** ein Plan mit Ziel 10–8, 0–5 oder 8–101 gesendet wird
- **THEN** lehnt der Server ihn mit einem Feldfehler ab und behält den vorherigen Stand

#### Scenario: Beide Seiten ändern das Ziel
- **GIVEN** ein Eintrag mit Ziel 8–10, offline auf 8–12 geändert, während der Assistent 6–10 setzt
- **WHEN** die App synchronisiert
- **THEN** entsteht ein Konflikt und nie das Ziel 6–12

### Requirement: Training aus Plan starten

Beim Start aus einem Plan MUST ein Training entstehen, das Planname als Titel, Plannotiz, Vorwertquelle und Planverweis übernimmt. Jeder Eintrag erzeugt einen Block mit Übung, Notiz und Superset-ID, zuerst die Aufwärmsätze, dann die Arbeitssätze als normale Sätze, alle ohne Werte.

#### Scenario: Plan starten
- **GIVEN** ein Plan mit Bankdrücken, 2 Aufwärmsätzen und 3 Arbeitssätzen
- **WHEN** der Nutzer den Plan startet
- **THEN** entsteht ein aktives Training mit einem Bankdrück-Block und den Sätzen W, W, 1, 2, 3 ohne gespeicherte Werte

#### Scenario: Plan offline starten
- **GIVEN** der Plan ist lokal vollständig vorhanden und das Gerät offline
- **WHEN** der Nutzer ihn startet
- **THEN** wird das Training sofort lokal angelegt und später synchronisiert

#### Scenario: Plan nach Start ändern
- **GIVEN** ein aus „Push“ gestartetes Training
- **WHEN** der Nutzer den Plan „Push“ danach bearbeitet
- **THEN** bleiben Blöcke und Sätze des gestarteten Trainings unverändert

### Requirement: Training als Plan speichern

Der Nutzer SHALL ein Training als Plan speichern können. Existiert ein nicht archivierter Plan mit gleichem Namen (ohne Groß-/Kleinschreibung), MUST die App fragen, ob dieser überschrieben oder ein neuer Plan angelegt wird. Aufwärmsätze werden gezählt, alle übrigen Sätze zählen als Arbeitssätze.

#### Scenario: Neuen Plan aus Training
- **GIVEN** ein Training „Beine“ mit Kniebeuge (1 Aufwärmsatz, 2 normale, 1 Dropsatz) und kein Plan „Beine“
- **WHEN** der Nutzer „Als Plan speichern“ wählt
- **THEN** entsteht ein Plan „Beine“ mit Kniebeuge, 1 Aufwärmsatz und 3 Arbeitssätzen

#### Scenario: Gleichnamigen Plan überschreiben
- **GIVEN** ein Plan „push“ existiert
- **WHEN** der Nutzer ein Training „Push“ als Plan speichert und „Überschreiben“ bestätigt
- **THEN** wird der bestehende Plan mit den Einträgen des Trainings ersetzt und kein zweiter Plan angelegt

### Requirement: Plan duplizieren

Langes Drücken auf einen Plan in der Planliste SHALL ein Kontext-Sheet mit „Duplizieren“ öffnen. Duplizieren SHALL einen neuen Plan „<Name> Kopie“ am Ende der Liste anlegen, der Einträge, Sätze, Notizen, Supersets und Vorwerte-Quelle übernimmt, und ihn im Planeditor öffnen. Plan, Einträge und Supersets MUST neue IDs bekommen.

#### Scenario: Kopie anlegen
- **GIVEN** die Pläne „Push“ und „Pull“, „Pull“ mit einem Superset aus Latzug und Rudern
- **WHEN** der Nutzer lange auf „Pull“ drückt und „Duplizieren“ wählt
- **THEN** stehen „Push“, „Pull“ und „Pull Kopie“ in der Liste, der Planeditor zeigt „Pull Kopie“, und die Kopie enthält Latzug und Rudern als Superset mit neuer Superset-ID

#### Scenario: Langer Name
- **GIVEN** ein Plan mit 160 Zeichen langem Namen
- **WHEN** er dupliziert wird
- **THEN** ist der neue Name 160 Zeichen lang und endet auf „ Kopie“

### Requirement: Übungsmenü im Planeditor

Jeder Eintrag im Planeditor SHALL ein Übungsmenü mit Verschieben, Ersetzen, Löschen und „Sätze bearbeiten“ bieten, erreichbar über den „…“-Knopf und langes Drücken. Bei nur einem Eintrag MUST „Verschieben“ fehlen. Änderungen MUST erst mit „Sichern“ gespeichert werden.

#### Scenario: Verschieben
- **GIVEN** ein Plan mit Latzug, TBar und HighRow
- **WHEN** der Nutzer HighRow im Neuordnen-Sheet an den Anfang zieht, „Fertig“ und dann „Sichern“ tippt
- **THEN** ist die gespeicherte Reihenfolge HighRow, Latzug, TBar

#### Scenario: Ersetzen
- **GIVEN** ein Eintrag „Latzug“ mit 3 Arbeitssätzen
- **WHEN** der Nutzer „Ersetzen“ wählt, „Klimmzug“ auswählt und sichert
- **THEN** steht an derselben Stelle „Klimmzug“ mit 3 Arbeitssätzen und derselben Eintrags-ID

#### Scenario: Nur ein Eintrag
- **GIVEN** ein Plan mit genau einem Eintrag
- **WHEN** der Nutzer das Übungsmenü öffnet
- **THEN** fehlt „Verschieben“, „Ersetzen“ wird angeboten

### Requirement: Superset auflösen

Ein Superset-Eintrag, der nach Verschieben oder Löschen keinen Nachbarn desselben Supersets mehr hat, SHALL zu einer normalen Übung werden.

#### Scenario: Löschen trennt Superset
- **GIVEN** TBar und HighRow bilden ein Superset
- **WHEN** der Nutzer TBar löscht und speichert
- **THEN** ist HighRow keinem Superset mehr zugeordnet

### Requirement: Planzeilen wischen und Aktionen

Planzeilen SHALL sich nach links wischen lassen, um den Plan nach Rückfrage zu archivieren; VoiceOver erreicht das über die Aktion „Archivieren“ und das Kontext-Sheet über „Aktionen“. Langes Drücken SHALL leichte Haptik geben. Im Bearbeiten-Modus MUST das Umordnen für VoiceOver über „Nach oben“ und „Nach unten“ gehen. Nach einem Ladefehler SHALL „Erneut laden“ angeboten werden.

#### Scenario: Plan wegwischen
- **GIVEN** der Plan „Push“ in der Planliste
- **WHEN** der Nutzer die Zeile nach links wischt und „Archivieren“ bestätigt
- **THEN** verschwindet die Zeile sofort, und VoiceOver sagt „„Push“ archiviert“ an

### Requirement: Speichern im Planeditor bestätigen

Im Planeditor SHALL rechts im Kopf die Kopftaste „Sichern“ stehen: mit Änderungen als Signaltaste, sonst (auch beim Laden, nach Ladefehler) gesperrt ohne Fläche in gesperrter Textfarbe. Beim Sichern zeigt sie einen Ladezustand; Erfolg bestätigt kurz „Plan gespeichert“, Fehler stehen oben nahe der Taste und werden angesagt. Auch beim Verlassen heißt die Wahl „Sichern“. Planeinträge zeigen Druckrückmeldung, lesen für VoiceOver Name und Sätze und bieten ihr Übungsmenü als Aktion.

#### Scenario: Plan speichern
- **GIVEN** ein geänderter Plan im Planeditor
- **WHEN** der Nutzer „Sichern“ tippt und das Speichern gelingt
- **THEN** erscheint kurz „Plan gespeichert“ mit Haptik und Ansage, ohne bleibenden Hinweis unter den Übungen

#### Scenario: Gesperrt ohne Änderung
- **GIVEN** ein gespeicherter Plan ist im Planeditor geöffnet und unverändert
- **WHEN** der Nutzer den Kopf betrachtet
- **THEN** steht „Sichern“ ohne Fläche in gesperrter Textfarbe und ist für VoiceOver deaktiviert; nach einer Namensänderung wird es die Signaltaste

### Requirement: Training als Plan speichern bestätigen

Beim Speichern eines Trainings als Plan MUST „Überschreiben“ rot sein, und Erfolg SHALL kurz bestätigt werden statt mit einem Dialog.

#### Scenario: Gleichnamigen Plan überschreiben
- **GIVEN** ein Plan „Push“ existiert
- **WHEN** der Nutzer das Training „Push“ als Plan speichert
- **THEN** ist „Überschreiben“ im Dialog rot, und nach dem Speichern erscheint kurz „„Push“ als Plan gespeichert“

### Requirement: Cardio-Blöcke im Plan

Ein Plan SHALL getrennt von den Planeinträgen höchstens 10 Cardio-Blöcke in einer Reihenfolge enthalten können. Ein Block MUST ID, Lage (vor oder nach dem Kraftteil), Art (Aufwärmen, Cool-down, eigenständig), eine bekannte Cardio-Sportart, eine Zieldauer von 1 bis 180 Minuten und optional einen Intensitätshinweis mit höchstens 200 Zeichen haben. Pläne ohne Blöcke MUST unverändert bleiben; ihre Notizen werden nicht umgewandelt.

#### Scenario: Ungültiger Block
- **WHEN** ein Plan mit einem Block von 0 Minuten oder einer unbekannten Sportart gespeichert wird
- **THEN** lehnt der Server ihn mit einem Feldfehler ab und behält den vorherigen Stand

#### Scenario: Bestehender Plan
- **GIVEN** ein Plan von vor dieser Änderung mit Cardio als Freitext in der Notiz
- **WHEN** der Nutzer ihn öffnet oder daraus startet
- **THEN** hat er keine Cardio-Blöcke, und Notiz und Einträge sind unverändert

### Requirement: Cardio im Planeditor

Der Planeditor SHALL die Cardio-Blöcke im Abschnitt „Cardio“ unter den Übungen zeigen, über ein Sheet anlegen und bearbeiten und per Wischen löschen.

#### Scenario: Aufwärmen und Cool-down anlegen
- **GIVEN** ein Plan „Push“ im Editor
- **WHEN** der Nutzer „Cardio hinzufügen“ wählt und „Vorher“, „Aufwärmen“, „Crosstrainer“, 5 min und „locker, leichtes Anschwitzen“ speichert, danach einen Block „Danach“, „Cool-down“, „Rad-Ergometer“, 10 min
- **THEN** zeigt der Abschnitt „Cardio“ „Crosstrainer · 5 min“ und „Rad-Ergometer · 10 min“, und nach dem Speichern enthält der Plan beide Blöcke in dieser Reihenfolge

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Block mit langem Intensitätshinweis
- **WHEN** der Abschnitt „Cardio“ oder das Block-Sheet angezeigt wird
- **THEN** läuft nichts über

### Requirement: Rückfrage in den Sheets des Planeditors

Die Sheets eines Cardio-Blocks und eines Planeintrags MUST bei geänderten Eingaben für X, Tippen auf den Hintergrund und Zurück gleich „Änderungen verwerfen?“ fragen und ohne Änderung sofort schließen. Als geändert MUST nur gelten, was vom Stand beim Öffnen abweicht; ein neuer Cardio-Block mit unveränderten Vorgaben zählt nicht.

#### Scenario: Geänderte Notiz und X
- **GIVEN** das Sheet eines Planeintrags, in dem der Nutzer die Notiz „Langsam“ eingetragen hat
- **WHEN** er das X tippt
- **THEN** fragt die App „Änderungen verwerfen?“; „Weiter bearbeiten“ behält die Notiz, „Verwerfen“ schließt das Sheet und lässt den Plan unverändert

#### Scenario: Neuer Cardio-Block ohne Änderung
- **GIVEN** das Sheet eines neuen Cardio-Blocks mit unveränderten Vorgaben
- **WHEN** der Nutzer das X oder den Hintergrund tippt oder zurückgeht
- **THEN** schließt das Sheet ohne Rückfrage, und der Plan bekommt keinen Block

### Requirement: Cardio-Blöcke synchronisieren

Die App SHALL die Cardio-Blöcke eines Plans und eines Trainings im Feld `cardioBlocks` senden und empfangen. Fehlt das Feld oder ist es `null`, MUST der Server die gespeicherten Blöcke unverändert lassen (ältere Apps, Workout-Schreib-Tools); eine leere Liste MUST alle Blöcke löschen, eine Liste MUST sie ersetzen, Löschen vor Einfügen in einer Transaktion. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Plan mit zwei Cardio-Blöcken auf dem Server
- **WHEN** eine ältere App den Plannamen ändert und `cardioBlocks` nicht sendet
- **THEN** bleiben beide Blöcke erhalten, und der neue Stand enthält sie

#### Scenario: Leere Liste
- **GIVEN** ein Plan mit zwei Cardio-Blöcken
- **WHEN** die App ihn mit leerer Liste `cardioBlocks` speichert
- **THEN** hat der Plan keine Cardio-Blöcke mehr

#### Scenario: Blöcke umordnen
- **GIVEN** ein Plan mit Blöcken A und B
- **WHEN** die App dieselben Blöcke mit gleichen IDs in der Reihenfolge B, A speichert
- **THEN** speichert der Server die neue Reihenfolge ohne Konflikt

### Requirement: Cardio-Blöcke beim Start, Duplizieren und Speichern als Plan

Beim Start aus einem Plan MUST das Training jeden Cardio-Block mit neuer ID, gleichen Werten und nicht abgehakt übernehmen. Duplizieren eines Plans MUST die Blöcke mit neuen IDs kopieren. „Als Plan speichern“ SHALL die Blöcke des Trainings ohne Erledigt-Merker übernehmen. „Training wiederholen“ übernimmt keine Blöcke.

#### Scenario: Plan mit Cardio starten
- **GIVEN** der Plan „Push“ mit „Crosstrainer · 5 min“ vorher und „Rad-Ergometer · 10 min“ danach
- **WHEN** der Nutzer „Push“ startet
- **THEN** zeigt das Training beide Blöcke offen, und eine spätere Änderung des Plans ändert sie nicht

#### Scenario: Plan duplizieren
- **GIVEN** der Plan „Push“ mit einem Cardio-Block
- **WHEN** der Nutzer ihn dupliziert
- **THEN** hat „Push Kopie“ denselben Block mit einer anderen ID

### Requirement: Intensitätshinweis an der Grenze

Der Intensitätshinweis eines Cardio-Blocks SHALL wie der Server nach Trim in UTF-16-Einheiten gezählt werden, Grenze 200. Ab 80 % der Grenze SHALL ein Zähler unter dem Feld stehen, darüber rot mit „bitte kürzen“. Über der Grenze MUST „Fertig“ gesperrt sein; Abbrechen und Wegwischen MUST wie bisher funktionieren. Die App MUST den Text nicht kürzen.

#### Scenario: Hinweis mit Emoji über der Grenze
- **GIVEN** das Sheet eines Cardio-Blocks im Planeditor
- **WHEN** der Nutzer 199 Buchstaben und ein Emoji eingibt (201 Einheiten nach Trim)
- **THEN** bleibt der Text vollständig im Feld, der Hinweis zeigt „201 / 200, bitte kürzen“, und „Fertig“ ist gesperrt

#### Scenario: Hinweis genau an der Grenze
- **WHEN** der Nutzer 198 Buchstaben und ein Emoji eingibt (200 Einheiten)
- **THEN** lässt „Fertig“ den Block übernehmen

#### Scenario: Kurzer Hinweis
- **WHEN** der Hinweis unter 160 Einheiten bleibt
- **THEN** zeigt das Sheet keinen Zähler

### Requirement: Startpläne übernehmen

Die App SHALL die Startpläne Ganzkörper, Oberkörper/Unterkörper und Push/Pull/Beine mit Vorschau anbieten, auch dauerhaft unter „Pläne“. Beim Übernehmen MUST sie alle Pläne des Programms zusammen oder keinen anlegen, ohne Rhythmus zusätzlich die Reihenfolge. Vorhandene Pläne und ein vorhandener Rhythmus MUST unverändert bleiben. Übernommene Pläne sind normale Pläne. Die Übernahme MUST mit geladenem Übungskatalog offline gelingen.

#### Scenario: Erstes Programm
- **GIVEN** ein Konto ohne Pläne und Rhythmus, der Übungskatalog ist geladen
- **WHEN** der Nutzer „Ganzkörper“ übernimmt
- **THEN** stehen „Ganzkörper A“ und „Ganzkörper B“ unter „Pläne“, der Rhythmus ist die Reihenfolge A, B ohne Wochenziel, und A ist als Nächstes dran

#### Scenario: Vorhandener Rhythmus
- **GIVEN** ein Plan „Push“ und ein Rhythmus mit festen Tagen
- **WHEN** der Nutzer „Push / Pull / Beine“ übernimmt
- **THEN** kommen drei Pläne am Ende dazu, der vorhandene „Push“ und der Rhythmus bleiben unverändert, und die Seite hat vorher „Dein Rhythmus bleibt unverändert.“ gezeigt

#### Scenario: Fehler mitten in der Übernahme
- **GIVEN** das Speichern des zweiten Plans oder des Rhythmus schlägt fehl
- **WHEN** der Nutzer übernimmt
- **THEN** ist kein Plan angelegt, nichts wartet auf den Sync, und die Seite zeigt „Der Startplan konnte nicht übernommen werden.“

#### Scenario: Doppelter Tipp
- **GIVEN** die Seite „Startplan wählen“
- **WHEN** der Nutzer die Übernahme zweimal schnell antippt
- **THEN** entstehen die Pläne genau einmal

#### Scenario: Ohne Übungskatalog
- **GIVEN** das Gerät ist offline und hat den Übungskatalog noch nie geladen
- **WHEN** der Nutzer die Seite öffnet
- **THEN** ist die Übernahme gesperrt, und die Seite bittet um eine einmalige Internetverbindung

### Requirement: Ziel eines Cardio-Blocks

Ein Cardio-Block in Plan und Training SHALL ein Ziel tragen können: keins, eine Zone 1–5, einen Bereich von–bis (40–230 bpm, von < bis) oder eine Intervall-Vorlage (mitgeliefert oder eigen, als Verweis). Der Server MUST ein ungültiges Ziel mit einem Feldfehler ablehnen. Start aus dem Plan, Duplizieren und „Als Plan speichern“ MUST das Ziel übernehmen.

#### Scenario: Zone im Plan
- **GIVEN** der Plan „Push“ mit „Crosstrainer · 5 min“ und Ziel „Zone 2“
- **WHEN** der Nutzer „Push“ startet
- **THEN** trägt der Block des Trainings das Ziel „Zone 2“, und eine spätere Änderung im Plan ändert ihn nicht

#### Scenario: Ungültiges Ziel
- **WHEN** ein Plan mit Zone 6, mit dem Bereich 150–140 oder mit einem Zonenziel samt bpm-Werten gespeichert wird
- **THEN** lehnt der Server ihn mit einem Feldfehler ab und behält den vorherigen Stand

### Requirement: Ziel im Block-Sheet

Das Sheet eines Cardio-Blocks SHALL im Abschnitt „Ziel“ „Ohne“, „Zone“, „Bereich“ und „Vorlage“ anbieten. Ein ungültiger Bereich MUST „Fertig“ sperren und den Grund nennen. Mit Vorlage MUST die Zieldauer aus der Vorlage kommen, auf volle Minuten aufgerundet und auf 1–180 begrenzt, und nicht einstellbar sein. Der Planeditor SHALL das Ziel in der Zeile nennen.

#### Scenario: Vorlage wählen
- **GIVEN** das Sheet eines Blocks mit 5 min
- **WHEN** der Nutzer „Vorlage“ und „4×4 (Norwegisch)“ wählt und „Fertig“ tippt
- **THEN** zeigt der Planeditor „40 min“ und „4×4 (Norwegisch)“

#### Scenario: Ungültiger Bereich
- **WHEN** der Nutzer den Bereich 150–140 eingibt
- **THEN** ist „Fertig“ gesperrt, und das Sheet nennt den erlaubten Bereich

### Requirement: Cardio direkt aus dem Plan starten

Der Planeditor SHALL je Cardio-Block „Starten“ anbieten. Es MUST das vorausgefüllte Start-Sheet öffnen und kein Krafttraining anlegen. Bei einem neuen oder ungesicherten Plan MUST „Starten“ deaktiviert sein und der Abschnitt den Grund nennen.

#### Scenario: Nur Cardio
- **GIVEN** der gesicherte Plan „Push“ mit „Crosstrainer · 5 min“ und kein aktives Training
- **WHEN** der Nutzer am Block „Starten“ tippt und im Start-Sheet startet
- **THEN** läuft eine Cardio-Einheit auf dem Crosstrainer, und es gibt kein aktives Krafttraining

#### Scenario: Ungesicherte Änderung
- **GIVEN** der Nutzer hat im Plan die Zieldauer geändert und nicht gesichert
- **WHEN** er den Abschnitt „Cardio“ ansieht
- **THEN** ist „Starten“ deaktiviert, und der Abschnitt sagt „Speichere den Plan, um Cardio zu starten.“

### Requirement: Neue Blockfelder im Sync

Fehlt bei einem gesendeten Cardio-Block das Ziel oder der Bezug zum Planblock, MUST der Server den gespeicherten Wert des Blocks mit derselben ID behalten; „kein Ziel“ sendet die App ausdrücklich. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Ältere App ändert den Plan
- **GIVEN** der Plan „Push“ mit einem Block mit Ziel „Zone 2“
- **WHEN** eine ältere App die Zieldauer auf 10 min ändert und kein Ziel sendet
- **THEN** hat der Block 10 min und weiter das Ziel „Zone 2“

#### Scenario: Ziel entfernen
- **GIVEN** derselbe Block
- **WHEN** der Nutzer in der aktuellen App „Ohne“ wählt und sichert
- **THEN** hat der Block kein Ziel mehr
