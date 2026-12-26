# exercise-catalog Specification

## Purpose
Übungskatalog aus unveränderlichen deutschen Basisübungen und eigenen Übungen mit Übungstyp, Kategorien, Muskeln, Rechenfaktoren, Suche, Archivierung, Zusammenführen und Muskelübersicht.

## Requirements

### Requirement: Übungstypen

Jede Übung MUST genau einen Übungstyp besitzen. Das System SHALL die Typen Kraft (Gewicht × Wiederholungen), Körpergewicht mit Zusatzlast, reines Körpergewicht, assistiert (Unterstützungsgewicht × Wiederholungen), auf Zeit (Dauer), auf Zeit mit Gewicht (Dauer, Zusatzgewicht freiwillig) und Tragen (Gewicht mit Strecke oder Dauer) anbieten. Unbekannte Typen aus dem Sync MUST abgelehnt und nicht still umgedeutet werden.

#### Scenario: Eingabefelder nach Typ
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** sie in einem Training angezeigt wird
- **THEN** enthält die Satzzeile nur ein Wiederholungsfeld und kein Gewichtsfeld

#### Scenario: Assistiertes Gewicht
- **GIVEN** eine assistierte Klimmzugübung
- **WHEN** der Nutzer 20 kg Unterstützung und 8 Wiederholungen einträgt
- **THEN** wird der Satz als 20 kg Unterstützung angezeigt und in Kennzahlen als Entlastung vom Körpergewicht behandelt

#### Scenario: Felder für Tragen
- **GIVEN** eine Übung vom Typ Tragen
- **WHEN** sie in einem Training angezeigt wird
- **THEN** enthält die Satzzeile Felder für Gewicht, Meter und Sekunden und keines für Wiederholungen

### Requirement: Basiskatalog

Das System MUST einen nur lesbaren Basiskatalog mit stabilen IDs, Typ, Haupt- und Hilfsmuskeln, Equipment und Faktoren bereitstellen. Basisübungen DÜRFEN durch Nutzer nicht verändert oder archiviert werden.

#### Scenario: Basisübung ändern
- **GIVEN** ein Nutzer kennt die ID einer Basisübung
- **WHEN** er versucht, sie umzubenennen oder zu archivieren
- **THEN** wird die Änderung abgelehnt und die Basisübung bleibt unverändert

### Requirement: Eigene Übungen

Der Nutzer SHALL eigene Übungen mit Name (1–160 Zeichen), Typ, Muskeln, Notiz sowie optionalem Körpergewichts- und Zusatzgewichtsfaktor anlegen, bearbeiten und archivieren können. Eigene Übungen MUST nur für ihren Eigentümer sichtbar sein.

#### Scenario: Eigene Übung offline anlegen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer die Übung „Landmine Press“ vom Typ Kraft anlegt
- **THEN** ist sie sofort mit stabiler ID lokal auswählbar und wird später synchronisiert

#### Scenario: Typ einer verwendeten Übung ändern
- **GIVEN** eine eigene Übung mit erfassten Sätzen in früheren Trainings
- **WHEN** der Nutzer ihren Typ ändert
- **THEN** warnt die App, dass bestehende Sätze nach dem neuen Typ ausgewertet werden, und speichert erst nach Bestätigung

#### Scenario: Typ mit anderer Messart
- **GIVEN** eine eigene Übung mit erfassten Sätzen in Wiederholungen
- **WHEN** der Nutzer ihren Typ auf „Auf Zeit“ ändert
- **THEN** sagt die App vor dem Speichern, dass bestehende Sätze ihre Werte und Einheiten behalten, und die Statistik zeigt beides getrennt

#### Scenario: Archivierte Übung in der Historie
- **GIVEN** eine eigene Übung wird in früheren Trainings und einem Plan verwendet
- **WHEN** der Nutzer sie archiviert
- **THEN** wird sie für neue Trainings nicht mehr angeboten, bleibt aber in Historie, Plan und Statistiken auflösbar

### Requirement: Übungsauswahl und Suche

Die Übungsauswahl SHALL nicht archivierte Basis- und eigene Übungen alphabetisch anzeigen, nach Körperregion filtern und nach deutschem oder englischem Namen unabhängig von Groß-/Kleinschreibung und Umlautschreibweise durchsuchen. Jedes Suchwort MUST in einem der Namen vorkommen; ein abschließendes „s“ bei Wörtern ab vier Zeichen MUST optional sein. Zuletzt verwendete Übungen werden zuerst angeboten.

#### Scenario: Suche
- **GIVEN** die Übungen „Kniebeuge“ und „Bulgarische Kniebeuge“
- **WHEN** der Nutzer „kniebeu“ eingibt
- **THEN** erscheinen beide Übungen in den Treffern

#### Scenario: Englische und gemischte Suche
- **GIVEN** die Basisübung „Kniebeugen (Langhantel)“ mit englischem Namen „Barbell Back Squat“
- **WHEN** der Nutzer „Squats“, „back squats“ oder „Kniebeugen barbell“ sucht
- **THEN** erscheint diese Übung in Auswahl und Verwaltung
- **AND** „front squats“ findet diese Übung nicht

#### Scenario: Mehrfachauswahl
- **GIVEN** die Übungsauswahl ist aus einem Training geöffnet
- **WHEN** der Nutzer zwei Übungen markiert und „Als Superset hinzufügen“ wählt
- **THEN** werden beide Übungen als Superset in das Training übernommen

#### Scenario: Nach Region filtern
- **GIVEN** „Klimmzüge im Untergriff“ mit Latissimus und Bizeps als Hauptmuskeln
- **WHEN** der Nutzer die Region „Arme“ wählt
- **THEN** erscheint die Übung in den Treffern, und mit der Region „Beine“ nicht

### Requirement: Rechenfaktoren

Jede Übung SHALL einen Körpergewichtsfaktor (Anteil des Körpergewichts, 0–100 %) und einen Zusatzgewichtsfaktor besitzen. Ein eigener Faktor hat Vorrang vor dem Katalogwert; ohne beides gilt 0 % Körpergewicht bei Krafttypen, 100 % bei Körpergewichtstypen und Zusatzgewichtsfaktor 1.

#### Scenario: Liegestütz mit Faktor
- **GIVEN** Liegestütz besitzt den Körpergewichtsfaktor 64 % und das maßgebliche Körpergewicht aus dem Check-in beträgt 80 kg
- **WHEN** das Volumen eines Satzes mit 10 Wiederholungen berechnet wird
- **THEN** beträgt es 512 kg

### Requirement: Übungen zusammenführen

Der Nutzer SHALL eine eigene Übung in eine andere eigene oder Basis-Übung zusammenführen können. Danach MUST alle Trainingsblöcke und Planeinträge des Nutzers auf die Zielübung verweisen und die Quellübung archiviert sein. Gespeicherte Übungsnamen in historischen Trainings bleiben erhalten.

#### Scenario: Doppelte Übung zusammenführen
- **GIVEN** die eigene Übung „Bankdrücken LH“ wird in zwei Trainings und einem Plan verwendet
- **WHEN** der Nutzer sie in die Basisübung „Bankdrücken“ zusammenführt
- **THEN** zählen beide Trainings für Verlauf, Vorwerte und Rekorde von „Bankdrücken“, der Plan verweist auf „Bankdrücken“ und „Bankdrücken LH“ ist archiviert

#### Scenario: Zusammenführen offline wiederholt
- **GIVEN** eine Zusammenführung wurde offline ausgeführt und ihre Sync-Mutation wird nach Netzwerkabbruch erneut gesendet
- **WHEN** das Backend sie verarbeitet
- **THEN** wird sie genau einmal angewendet

#### Scenario: Fremde Zielübung
- **GIVEN** Nutzer A gibt die ID einer eigenen Übung von Nutzer B als Ziel an
- **WHEN** das Backend die Zusammenführung verarbeitet
- **THEN** wird sie ohne Änderung und ohne Datenoffenlegung abgelehnt

### Requirement: Deutscher Basiskatalog

Der Basiskatalog SHALL gängige Übungen mit deutschem und englischem Namen, Equipment, mindestens einem Hauptmuskel aus der festen Muskelliste und einer kurzen Anleitung enthalten. Bestehende Basisübungen MUST ihre IDs behalten. Er SHALL alle Kraft- und Körpergewichtsübungen des MIT-lizenzierten exercises-dataset ohne Medien enthalten, ohne Dehn-, Mobilitäts- und reine Cardio-Übungen; Duplikate und Übungen, die einer Basisübung entsprechen, MUST NOT doppelt erscheinen.

#### Scenario: Basisübung ansehen
- **GIVEN** die Basisübung „Bankdrücken (Langhantel)“
- **WHEN** der Nutzer sie im Katalog öffnet
- **THEN** sieht er Equipment „Langhantel“, eine Anleitung und Brust als Hauptmuskel

#### Scenario: Bisherige Übung
- **GIVEN** ein Training mit der früheren Basisübung „Barbell Bench Press“
- **WHEN** der neue Katalog ausgeliefert ist
- **THEN** zeigt der Katalog dieselbe Übung als „Bankdrücken (Langhantel)“ und das Training behält seinen Namen

#### Scenario: Katalogkorrektur Butterfly
- **GIVEN** die Basisübung „Butterfly (Maschine)“ mit vorderer Schulter als Hilfsmuskel
- **WHEN** die Katalogversion `2026.11.1` ausgeliefert ist
- **THEN** hat sie nur Brust als Hauptmuskel und keine Hilfsmuskeln, und die App zeigt diesen Stand nach dem nächsten Laden des Katalogs

#### Scenario: Übung aus dem Dataset
- **GIVEN** die Katalogversion `2026.12.1`
- **WHEN** der Nutzer in der Übungsauswahl die Region Schultern öffnet
- **THEN** findet er dort „Seitheben sitzend (Kurzhantel)“ mit seitlicher Schulter als Hauptmuskel, Equipment „Kurzhantel“ und einer deutschen Anleitung

#### Scenario: Bestehende Übung im Dataset
- **GIVEN** das Dataset enthält „barbell bench press“
- **WHEN** die Katalogversion `2026.12.1` ausgeliefert ist
- **THEN** gibt es genau eine Übung „Bankdrücken (Langhantel)“ mit ihrer bisherigen ID

### Requirement: Muskel-Vorschlag beim Anlegen

Solange eine eigene Übung keine Muskeln hat, SHALL der Editor die Muskeln der Übung mit dem ähnlichsten Namen vorschlagen. Equipment allein MUST NOT zu einem Vorschlag führen.

#### Scenario: Vorschlag übernehmen
- **GIVEN** der Katalog enthält „Schrägbankdrücken (Kurzhantel)“
- **WHEN** der Nutzer eine neue Übung „schraegbankdruecken kh“ benennt und „Übernehmen“ tippt
- **THEN** stehen Brust als Haupt- sowie vordere Schulter und Trizeps als Hilfsmuskeln im Editor

#### Scenario: Kein Vorschlag
- **GIVEN** der Name „Kurzhantel“
- **WHEN** der Editor einen Vorschlag sucht
- **THEN** erscheint keiner

### Requirement: Muskeln einer Übung

Jede Übung SHALL bis zu 3 Hauptmuskeln und bis zu 6 Hilfsmuskeln aus einer festen Liste von 18 Regionen haben können. App und Backend MUST die Liste in derselben Reihenfolge führen. Ein Muskel MUST NOT gleichzeitig Haupt- und Hilfsmuskel derselben Übung sein. Eigene Übungen SHALL im Übungseditor per Tipp auf Muskel-Chip oder Körperkarte bearbeitbar sein, Basisübungen MUST ihre Katalogwerte nur anzeigen. Das Backend MUST unbekannte Schlüssel, Wiederholungen und Überschneidungen ablehnen.

#### Scenario: Muskeln wählen
- **GIVEN** eine eigene Übung „Schrägbankdrücken“ ohne Muskeln
- **WHEN** der Nutzer Brust als Hauptmuskel sowie Trizeps und vordere Schulter als Hilfsmuskeln wählt und speichert
- **THEN** zeigt der Editor die Brust voll und Trizeps und vordere Schulter halb eingefärbt, und die Werte werden synchronisiert

#### Scenario: Ein Tipp je Rolle
- **GIVEN** eine eigene Übung ohne Muskeln
- **WHEN** der Nutzer den Chip „Brust“ dreimal antippt
- **THEN** zeigt er nacheinander „Brust · Primär“ (gefüllt), „Brust · Sekundär“ (umrandet) und „Brust“ ohne Rolle, und die Körperkarte färbt die Brust jeweils gleich ein

#### Scenario: Überschneidung gesperrt
- **GIVEN** Brust ist primär
- **WHEN** der Nutzer den Chip „Brust“ antippt
- **THEN** ist Brust nur noch sekundär und steht nie in beiden Listen

#### Scenario: Primär voll
- **GIVEN** drei primäre Muskeln
- **WHEN** der Nutzer den Chip „Bizeps“ antippt
- **THEN** wird Bizeps sekundär, und direkt unter der Körperkarte erscheint als Live-Region der Hinweis „Primär voll (höchstens 3): Bizeps ist jetzt sekundär.“

#### Scenario: Sekundär voll
- **GIVEN** sechs sekundäre Muskeln und Brust ist primär
- **WHEN** der Nutzer den Chip „Brust“ antippt
- **THEN** ist Brust ohne Rolle, und der Hinweis „Sekundär voll (höchstens 6): Brust ist entfernt. Erst einen sekundären Muskel entfernen.“ erscheint

#### Scenario: Plätze unbekannter Muskeln
- **GIVEN** ein unbekannter primärer Schlüssel einer neueren App-Version und zwei primäre Muskeln
- **WHEN** der Nutzer einen weiteren Muskel antippt
- **THEN** wird er sekundär, und der Hinweis nennt die echte Höchstzahl 3 und dass 1 Platz durch unbekannte Muskeln aus neuerer App-Version belegt ist

#### Scenario: Vorschlag normalisiert übernehmen
- **GIVEN** ein Katalog- oder KI-Vorschlag mit Wiederholungen, Überschneidungen oder zu vielen Muskeln
- **WHEN** der Nutzer ihn übernimmt
- **THEN** stehen Wiederholungen nur einmal, Überschneidungen nur primär, und jede Liste ist auf die freien Plätze gekürzt

#### Scenario: Beide voll
- **GIVEN** drei primäre und sechs sekundäre Muskeln
- **WHEN** der Nutzer einen Muskel ohne Rolle antippt
- **THEN** bleibt er ohne Rolle, und der Hinweis bittet, zuerst einen Muskel zu entfernen

#### Scenario: Rotatorenmanschette zuordnen
- **GIVEN** eine eigene Übung „Außenrotation (Kabelzug)“ ohne Muskeln
- **WHEN** der Nutzer die Rotatorenmanschette als Hauptmuskel und die hintere Schulter als Hilfsmuskel wählt und speichert
- **THEN** steht die Rotatorenmanschette unter „Rücken“ direkt nach der hinteren Schulter
- **AND** das Backend akzeptiert die Auswahl, die Rückansicht der Körperkarte färbt die Fläche auf dem Schulterblatt ein, und Muskelübersicht sowie `get_muscle_volume` zählen die Sätze bei der Rotatorenmanschette

#### Scenario: Unbekannte Muskeln bleiben erhalten
- **GIVEN** eine Übung mit einem Muskelschlüssel, den diese App-Version nicht kennt
- **WHEN** der Nutzer die Übung im Editor ändert und speichert
- **THEN** sendet die App den unbekannten Schlüssel unverändert an derselben Liste zurück, und er belegt einen Platz in der Höchstzahl

### Requirement: Sätze je Muskel

Die App SHALL je Muskel die Arbeitssätze zählen. Ein Hauptmuskel zählt 1 je Arbeitssatz, ein Hilfsmuskel 0,5. Aufwärmsätze MUST NOT zählen.

#### Scenario: Geplante Sätze
- **GIVEN** ein Plan mit Bankdrücken (Haupt Brust, Hilfs Trizeps) mit 4 Arbeitssätzen und Trizepsdrücken (Haupt Trizeps) mit 3 Arbeitssätzen
- **WHEN** die Muskelübersicht diesen Plan zeigt
- **THEN** stehen bei Brust 4 Sätze und bei Trizeps 5 Sätze

#### Scenario: Trainierte Sätze
- **GIVEN** zwei abgeschlossene Trainings in den letzten 7 Tagen mit je 2 Aufwärm- und 3 Arbeitssätzen Kniebeugen (Haupt Quadrizeps)
- **WHEN** die Übersicht „Trainiert, 7 Tage“ zeigt
- **THEN** stehen bei Quadrizeps 6 Sätze

### Requirement: Muskelübersicht

Die App SHALL eine Körperkarte mit Vorder- und Rückansicht zeigen, deren Farbstufen der Satzzahl je Muskel folgen. Die Übersicht SHALL zwischen „Geplant“ (alle aktiven Pläne oder ein einzelner Plan) und „Trainiert“ (letzte 7 Tage oder Ø pro Woche der letzten 28 Tage) umschalten. Übungen ohne Muskelangabe MUST als Hinweis genannt werden.

#### Scenario: Gesamtbild aller Pläne
- **GIVEN** die aktiven Pläne „Push“ und „Pull“ trainieren keine Beine
- **WHEN** der Nutzer „Geplant, Alle Pläne“ öffnet
- **THEN** sind Quadrizeps, Beinbeuger, Gesäß und Waden grau und stehen mit 0 Sätzen in der Liste

#### Scenario: Ein Plan
- **GIVEN** die Übersicht zeigt alle Pläne
- **WHEN** der Nutzer unter „Plan“ den Plan „Pull“ wählt
- **THEN** zeigt Karte und Liste nur die Sätze aus „Pull“

#### Scenario: Muskel antippen
- **GIVEN** die Übersicht zeigt Brust mit 8 Sätzen
- **WHEN** der Nutzer auf die Brust tippt
- **THEN** listet ein Sheet die beitragenden Übungen mit ihren Sätzen und ob die Brust dort Haupt- oder Hilfsmuskel ist

### Requirement: Muskeln im Plan-Editor

Der Plan-Editor SHALL eine Körperkarte des Plans zeigen, sobald er eine Übung enthält. Sie MUST dem aktuellen, auch ungespeicherten Stand folgen.

#### Scenario: Übung hinzufügen
- **GIVEN** ein Plan mit nur Bankdrücken
- **WHEN** der Nutzer Klimmzüge hinzufügt
- **THEN** färbt die Karte sofort zusätzlich den Latissimus ein

### Requirement: Muskeln nachtragen

Die App SHALL den Übungseditor aus dem Übungsmenü eines Trainings und aus der Liste „Ohne Muskeln“ der Muskelübersicht öffnen. Übungen, die nicht im Katalog bekannt sind, MUST NOT einen Editor anbieten.

#### Scenario: Aus dem Training
- **GIVEN** ein aktives Training mit der eigenen Übung „Schrägbankdrücken“
- **WHEN** der Nutzer im Übungsmenü „Übung bearbeiten“ wählt
- **THEN** öffnet sich der Übungseditor mit dem Abschnitt „Muskeln“

#### Scenario: Aus der Übersicht
- **GIVEN** die Übersicht listet „Curls“ unter „Ohne Muskeln“
- **WHEN** der Nutzer „Curls“ antippt, Bizeps als Hauptmuskel wählt und speichert
- **THEN** fehlt „Curls“ in der Gruppe und die Karte zählt die Sätze beim Bizeps

### Requirement: Muskeln im Dialog mit der KI ermitteln

Der Übungseditor SHALL für bearbeitbare Übungen mit Namen „Mit KI ermitteln“ anbieten. Die KI SHALL entweder höchstens zwei Rückfragen mit Antwort-Optionen stellen oder Haupt- und Hilfsmuskeln aus den 18 Muskel-Schlüsseln mit kurzer Begründung vorschlagen. Ein Vorschlag MUST erst nach „Übernehmen“ in den Editor gelangen und MUST NOT automatisch gespeichert werden.

#### Scenario: Rückfrage und Vorschlag
- **GIVEN** eine eigene Übung „Rudern Maschine“
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt, die KI nach dem Griff fragt und er „Eng“ wählt
- **THEN** zeigt das Sheet einen Vorschlag auf der Körperkarte, und nach „Übernehmen“ stehen die Muskeln im Editor

#### Scenario: Höchstens zwei Rückfragen
- **GIVEN** zwei beantwortete Rückfragen
- **WHEN** die App erneut anfragt
- **THEN** antwortet der Server nur mit einem Vorschlag oder einem Fehler

#### Scenario: Nur unbekannte Muskeln
- **GIVEN** die KI schlägt nur Muskeln vor, die diese App-Version nicht kennt
- **WHEN** das Sheet den Vorschlag zeigt
- **THEN** erscheint ein Hinweis statt „Übernehmen“, und es gibt keinen Fehler

### Requirement: Kontingent und Fehler

Der Server SHALL KI-Anfragen pro Nutzer und Tag begrenzen und bei Überschreitung 429 mit `daily_budget_exhausted` antworten. Die App MUST Fehler verständlich anzeigen und einen erneuten Versuch anbieten.

#### Scenario: Tageslimit
- **GIVEN** das Tageslimit ist erreicht
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt
- **THEN** zeigt das Sheet „Das Tageslimit für KI-Anfragen ist erreicht. Morgen geht es wieder.“

#### Scenario: Unerwartete Antwort der KI
- **GIVEN** der Anbieter liefert eine Antwort ohne lesbaren Ausgabetext
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt
- **THEN** antwortet der Server mit 502 `invalid_provider_response`, und das Sheet bietet einen erneuten Versuch an

### Requirement: Übungen ohne Muskeln finden

Die Übungsverwaltung SHALL einen Schalter „Nur ohne Muskeln“ anbieten. Die Muskelübersicht SHALL unabhängig von Plänen und Trainings die Zeile „Alle Übungen ohne Muskeln“ mit der Anzahl nicht archivierter Übungen ohne Muskeln zeigen. Die Zeile MUST die Übungsverwaltung mit eingeschaltetem Schalter öffnen. Ohne solche Übungen MUST sie „Keine“ zeigen und darf nicht antippbar sein.

#### Scenario: Übung außerhalb der Pläne
- **GIVEN** die eigene Übung „Facepulls“ ohne Muskeln steht in keinem Plan und wurde nie trainiert
- **WHEN** der Nutzer in der Muskelübersicht „Alle Übungen ohne Muskeln“ antippt
- **THEN** öffnet sich die Übungsverwaltung mit „Nur ohne Muskeln“ und listet „Facepulls“

#### Scenario: Filter in der Übungsverwaltung
- **GIVEN** „Schulterdrücken“ hat Brust als Hauptmuskel, „Facepulls“ hat keine Muskeln
- **WHEN** der Nutzer „Nur ohne Muskeln“ einschaltet
- **THEN** erscheint „Facepulls“ und „Schulterdrücken“ nicht

### Requirement: Nur bearbeitbare Übungen ohne Muskeln

Filter und Zeile „Alle Übungen ohne Muskeln“ MUST nur eigene Übungen ohne Haupt- und Hilfsmuskeln berücksichtigen. Schreibgeschützte Basisübungen MUST NOT erscheinen, weil der Nutzer ihre Muskeln nicht nachtragen kann.

#### Scenario: Basisübung ohne Muskeln
- **GIVEN** eine Basisübung hat keine Muskeln und alle eigenen Übungen haben Muskeln
- **WHEN** der Nutzer die Muskelübersicht öffnet
- **THEN** zeigt „Alle Übungen ohne Muskeln“ den Wert „Keine“

### Requirement: Muskeln eigener Übungen betrieblich korrigieren

Ein einmaliger Befehl im API-Image SHALL die Muskeln eigener Übungen korrigieren. Er MUST nur eigene, nicht archivierte Übungen mit gleichem Namen (getrimmt, ohne Groß-/Kleinschreibung) treffen und jede Änderung wie ein Sync-Push mit neuer Version in den Änderungsfeed schreiben. Ohne `apply` SHALL er denselben Weg gehen und zurückrollen. Ungültige, mehrdeutige, abgelehnte oder nicht gefundene Einträge MUST das Anwenden ganz verhindern. Die Ausgabe MUST NOT E-Mail oder Übungsnamen enthalten.

#### Scenario: Probelauf
- **GIVEN** die eigene Übung „Latzug“ hat Trapez als Hauptmuskel
- **WHEN** der Betreiber den Befehl ohne `apply` mit „latzug“, Latissimus als Haupt- sowie Bizeps und Unterarme als Hilfsmuskeln ausführt
- **THEN** meldet er „#1 matched“ mit alten und neuen Schlüsseln ohne den Namen, und Übung und Änderungsfeed bleiben unverändert

#### Scenario: Korrektur erreicht die Geräte
- **GIVEN** derselbe Auftrag mit `apply`
- **WHEN** der Befehl läuft
- **THEN** hat „Latzug“ die neuen Muskeln in Version 2, der Änderungsfeed enthält sie als neuen Batch, und ein Gerät, das noch Version 1 sendet, erhält `stale_base_version` mit Serverversion 2

#### Scenario: Unbekannter Name
- **GIVEN** der Auftrag mit `apply` nennt zusätzlich „Klimmzug“, den es im Konto nicht gibt
- **WHEN** der Befehl läuft
- **THEN** meldet er „unmatched“, endet mit Fehler und ändert keine Übung

#### Scenario: Abgelehnte Änderung
- **GIVEN** die reguläre Prüfung eigener Übungen lehnt die Änderung an „Latzug“ ab
- **WHEN** der Betreiber den Probelauf startet
- **THEN** meldet er „rejected“ wie beim Anwenden und endet mit Fehler

#### Scenario: Geräteübergabe läuft
- **GIVEN** eine Geräteübergabe ist offen
- **WHEN** der Befehl läuft, mit oder ohne `apply`
- **THEN** endet er mit „Not applied“ und einem Hinweis, und nichts wird geschrieben

### Requirement: Ausnahme für das Betreiberkonto

Der Befehl wählt das Konto per E-Mail aus einem Secret und weicht damit bewusst von der Regel ab, den Nutzer nur aus der Sitzung abzuleiten. Die Ausnahme MUST eng bleiben: nur das eigene Betreiberkonto mit der Rolle `AccountOwner`, nur die Muskelzuordnung eigener Übungen, nur per manuellem Aufruf auf dem Server. Ein anderes Konto MUST abgelehnt werden, auch ein Admin mit der Rolle `AccountOperator` ohne `AccountOwner`.

#### Scenario: Fremdes Konto
- **GIVEN** die E-Mail gehört einem Konto ohne Betreiberrolle
- **WHEN** der Befehl läuft
- **THEN** endet er mit Fehler, ohne Übungen dieses Kontos zu lesen oder zu ändern

#### Scenario: Admin ohne Betreiberrolle
- **GIVEN** die E-Mail gehört einem in der App beförderten Admin, der nicht Betreiber ist
- **WHEN** der Befehl läuft
- **THEN** endet er mit Fehler, ohne Übungen dieses Kontos zu lesen oder zu ändern

### Requirement: Körperregionen

App und Backend SHALL jeden der 18 Muskeln genau einer von sechs Körperregionen zuordnen: Brust, Rücken, Schultern, Arme, Beine und Rumpf. Die Regionen einer Übung MUST nur aus ihren Hauptmuskeln folgen, jede Region einmal in dieser Reihenfolge; Hilfsmuskeln zählen nicht. Ohne bekannten Hauptmuskel SHALL sie unter „Ohne Muskelzuordnung“ stehen. Zuordnung und Fälle stehen in `contracts/fixtures/muscle-regions.json`.

#### Scenario: Übung in mehreren Regionen
- **GIVEN** „Kreuzheben (Langhantel)“ mit Beinbeuger, unterem Rücken und Gesäß als Hauptmuskeln
- **WHEN** der Nutzer die Übungsverwaltung nach Regionen gruppiert ansieht
- **THEN** steht die Übung unter „Rücken“ und unter „Beine“, aber nicht unter „Rumpf“

#### Scenario: Übung ohne Muskeln
- **GIVEN** eine eigene Übung ohne Hauptmuskeln
- **WHEN** der Nutzer die Übungsauswahl öffnet
- **THEN** steht sie unter „Ohne Muskelzuordnung“ und erscheint nach dem Eintragen von Bizeps als Hauptmuskel unter „Arme“

### Requirement: Übungseditor schützt Änderungen

Verlässt der Nutzer den Übungseditor mit ungespeicherten Änderungen an Name, Typ, Notiz, Faktoren oder Muskeln, SHALL ein Dialog „Sichern“, „Verwerfen“ (rot) und „Abbrechen“ anbieten. Die Faktorfelder SHALL eine dauerhafte Beschriftung haben („Körpergewicht“ mit „%“, „Zusatzgewicht-Faktor“), nicht nur einen Platzhalter.

#### Scenario: Zurück mit Änderung
- **GIVEN** der Nutzer hat im Editor einer eigenen Übung die Notiz geändert
- **WHEN** er zurückwischt
- **THEN** bleibt der Editor offen und ein Dialog bietet „Sichern“, „Verwerfen“ und „Abbrechen“

#### Scenario: Zurück ohne Änderung
- **GIVEN** der Nutzer hat im Editor nichts geändert
- **WHEN** er zurückwischt
- **THEN** schließt der Editor ohne Rückfrage

### Requirement: Übungslisten und Körperkarte bedienbar

Übungsauswahl und Übungsverwaltung SHALL nach einem Ladefehler „Erneut laden“ anbieten. Ist eine Körperkarte antippbar, SHALL VoiceOver jeden eingefärbten Muskel als Aktion der Karte erreichen. Muskel-Chips SHALL beim Wechsel der Rolle Auswahl-Haptik geben.

#### Scenario: Ladefehler in der Übungsauswahl
- **GIVEN** das Lesen der Übungen scheitert
- **WHEN** die Übungsauswahl erscheint
- **THEN** zeigt sie die Fehlermeldung mit „Erneut laden“, und ein Tipp lädt erneut

### Requirement: Mobilitätskatalog

Das System SHALL neben dem Kraftkatalog einen eigenen, nur lesbaren Katalog für Dehnen, Mobilität und Faszienrolle bereitstellen. Jeder Eintrag MUST eine stabile UUIDv5-ID, einen deutschen und einen englischen Namen, eine deutsche Anleitung, eine Art (Dehnen, Mobilität, Faszienrolle), Körperregionen, Equipment, „je Seite“ und eine Standarddauer in Sekunden haben.

#### Scenario: Eintrag ansehen
- **GIVEN** der Mobilitätskatalog der Version `2026.12.1-mobility`
- **WHEN** der Nutzer in der Übungsbibliothek das Segment „Dehnen & Mobilität“ öffnet und „Beinbeuger-Dehnung“ wählt
- **THEN** sieht er Anleitung, „je Seite“ und die Standarddauer von 30 Sekunden

#### Scenario: Stabile ID
- **GIVEN** der Dataset-Eintrag „1511“ (hamstring stretch)
- **THEN** hat der Katalogeintrag die UUIDv5 `0c4bab96-a5c1-58e1-bd9f-dc86e83e1a50`

### Requirement: Herkunft des Mobilitätskatalogs

Der Mobilitätskatalog MUST aus den Dehn-, Mobilitäts- und Faszienrollen-Einträgen des MIT-lizenzierten exercises-dataset ohne Medien bestehen. Cardio-, Plyometrie- und Konditionseinträge MUST fehlen. Jeder ausgelassene Eintrag MUST mit Grund in der Katalog-Notice stehen.

#### Scenario: Ausgelassener Eintrag
- **GIVEN** der Dataset-Eintrag „jump rope“
- **THEN** steht er nicht im Mobilitätskatalog, und die Notice nennt ihn mit Grund

### Requirement: Mobilitätskatalog getrennt vom Kraftkatalog

Mobilitätseinträge MUST NOT in Übungsauswahl, Alternativen, Muskelvolumen oder Statistik des Kraftkatalogs vorkommen. Der Endpunkt MUST nur angemeldeten Nutzern alle Einträge ohne Paging liefern.

#### Scenario: Keine Dehnung als Alternative
- **GIVEN** der Mobilitätskatalog enthält Waden-Dehnungen
- **WHEN** Alternativen für eine Wadenübung des Kraftkatalogs berechnet werden
- **THEN** kommt keine Dehnung vor

### Requirement: Suche und Filter im Mobilitätskatalog

Die Suche MUST jedes Suchwort im deutschen oder englischen Namen suchen; ein abschließendes „s“ bei Wörtern ab vier Zeichen ist optional. Die Liste MUST sich nach Art und Region filtern lassen. Die App MUST den Katalog nach dem ersten Laden auch offline anzeigen.

#### Scenario: Suche unter dem englischen Namen
- **GIVEN** der Eintrag „Beinbeuger-Dehnung“ mit englischem Namen „Hamstring Stretch“
- **WHEN** der Nutzer „hamstring“ oder „hamstrings“ in der App sucht oder `search_mobility_exercises` damit aufruft
- **THEN** erscheint der Eintrag in den Treffern

#### Scenario: Filter
- **WHEN** der Nutzer die Art „Faszienrolle“ und die Region „Rücken“ wählt
- **THEN** zeigt die Liste nur Faszienrollen-Einträge mit dieser Region

#### Scenario: Offline
- **GIVEN** der Katalog wurde einmal geladen und das Gerät ist offline
- **WHEN** der Nutzer das Segment öffnet
- **THEN** erscheint der gecachte Katalog

### Requirement: Muskelvorschlag nur mit KI-Zustimmung

„Mit KI ermitteln“ SHALL dieselbe Zustimmung zur KI-Auswertung verlangen wie die Mahlzeit-Schätzung (`ai-meal-estimation`). Ohne bekannte Zustimmung MUST die App den Zustimmungsdialog vor dem Sheet zeigen; „Abbrechen“ MUST ohne Anfrage enden. Der Server MUST den Vorschlag ohne Zustimmung mit `403 ai_consent_required` ablehnen. Meldet er das im offenen Sheet, MUST die App den Dialog zeigen und nach „Zustimmen“ genau einmal wiederholen, nach „Abbrechen“ das Sheet ohne Vorschlag schließen.

#### Scenario: Muskelvorschlag ohne Zustimmung
- **GIVEN** ein Nutzer ohne Zustimmung bearbeitet eine eigene Übung „Rudern Maschine“
- **WHEN** er „Mit KI ermitteln“ tippt
- **THEN** zeigt die App den Dialog „KI-Auswertung erlauben?“ und öffnet das Sheet erst nach „Zustimmen“

#### Scenario: Zustimmung abgelehnt
- **GIVEN** der Zustimmungsdialog vor dem Muskelvorschlag ist offen
- **WHEN** der Nutzer „Abbrechen“ tippt
- **THEN** öffnet sich kein Sheet, und es geht keine Anfrage an den Server

#### Scenario: Widerruf während des Dialogs mit der KI
- **GIVEN** das Sheet ist offen und die Zustimmung wurde inzwischen auf einem anderen Gerät widerrufen
- **WHEN** der Server die nächste Anfrage mit `ai_consent_required` ablehnt
- **THEN** zeigt die App den Zustimmungsdialog und wiederholt die Anfrage nach „Zustimmen“ genau einmal

### Requirement: Eigene Antwort an der Servergrenze

Die eigene Antwort im KI-Dialog SHALL wie der Server nach Trim in UTF-16-Einheiten gezählt werden, Grenze 300. Ab 80 % der Grenze SHALL ein Zähler unter dem Feld stehen, darüber rot mit „bitte kürzen“. Über der Grenze MUST Senden per Taste und Eingabetaste gesperrt sein. Die App MUST den Text nicht kürzen.

#### Scenario: Antwort mit Emoji über der Grenze
- **GIVEN** eine Rückfrage der KI
- **WHEN** der Nutzer 299 Buchstaben und ein Emoji eingibt (301 Einheiten)
- **THEN** bleibt der Text vollständig im Feld, der Hinweis zeigt „301 / 300, bitte kürzen“, „Antworten“ ist gesperrt, und es geht keine Anfrage an den Server

#### Scenario: Antwort genau an der Grenze
- **WHEN** der Nutzer 298 Buchstaben und ein Emoji eingibt (300 Einheiten)
- **THEN** lässt sich die Antwort senden

#### Scenario: Kurze Antwort
- **WHEN** die Antwort unter 240 Einheiten bleibt
- **THEN** zeigt das Sheet keinen Zähler

### Requirement: Halte- und Trageübungen im Basiskatalog

Statische Halteübungen des Basiskatalogs (etwa Unterarmstütz, Seitstütz, L-Sit, Handstand, Front Lever) MUST den Typ „auf Zeit“ tragen, der Unterarmstütz mit Zusatzgewicht „auf Zeit mit Gewicht“, Farmer's Walk und einarmiges Überkopftragen „Tragen“. Übungen mit Bewegung im Stütz bleiben bei Wiederholungen. Der Wechsel MUST NOT gespeicherte Sätze oder den Übungstyp gespeicherter Trainings ändern.

#### Scenario: Altes Training nach dem Wechsel
- **GIVEN** ein Training vor dem Wechsel enthält einen Unterarmstütz mit 60 Wiederholungen
- **WHEN** der Nutzer es nach dem Wechsel öffnet
- **THEN** zeigt es weiter 60 Wiederholungen und kein Sekundenfeld

### Requirement: Katalog für ältere Apps

Der Katalog-Endpunkt SHALL neue Übungstypen nur an Apps liefern, die mindestens `SyncProtocol.TimedSetsVersion` angeben. Sonst MUST er „auf Zeit“ als reines Körpergewicht, „auf Zeit mit Gewicht“ als Körpergewicht mit Zusatzlast und „Tragen“ als Kraft liefern.

#### Scenario: App ohne Angabe
- **GIVEN** eine ältere App, die keine Protokollversion mitschickt
- **WHEN** sie den Katalog lädt
- **THEN** enthält er dieselben Übungen, der Unterarmstütz ist reines Körpergewicht, und kein Typ ist ihr unbekannt

### Requirement: Zeichnung in der Übungsansicht

Die Ansicht einer Katalogübung mit zugeordneter Zeichnung SHALL diese ohne Netz in Textfarbe der Farbwelt zeigen und zwischen zwei Positionen wechseln. Die Bewegung MUST sich anhalten lassen und MUST ruhen, solange die Ansicht nicht sichtbar oder die App nicht aktiv ist. Bei „Bewegung reduzieren“ SHALL nur die erste Position erscheinen. VoiceOver SHALL die Zeichnung mit dem Namen der Übung lesen. Eine nicht lesbare Zeichnung MUST ohne Fehlermeldung entfallen.

#### Scenario: Animierte Zeichnung
- **GIVEN** das Gerät ist offline und „Bewegung reduzieren“ ist aus
- **WHEN** der Nutzer „Bankdrücken (Langhantel)“ in der Übungsverwaltung öffnet
- **THEN** wechselt die Zeichnung zwischen gestreckten und gebeugten Armen
- **AND** „Animation anhalten“ lässt sie stehen, „Animation abspielen“ setzt sie fort

#### Scenario: Bewegung reduzieren
- **GIVEN** „Bewegung reduzieren“ ist an
- **WHEN** der Nutzer dieselbe Übung öffnet
- **THEN** zeigt sie nur die erste Position und keine Taste zum Anhalten

#### Scenario: Übung ohne Zeichnung
- **GIVEN** eine Katalogübung ohne zugeordnete Zeichnung
- **WHEN** der Nutzer sie öffnet
- **THEN** beginnt die Ansicht nach dem Hinweis mit „Übung“, ohne Platzhalter

### Requirement: Standbild in der Übungsauswahl

Die Übungsauswahl SHALL bei Übungen mit zugeordneter Zeichnung rechts in der Zeile ein Standbild der ersten Position zeigen. Zeilen ohne Zeichnung MUST unverändert bleiben. Der Platz MUST vor dem Laden feststehen. Für VoiceOver MUST die Zeile ein Element mit dem Namen der Übung bleiben; das Standbild ist ausgeblendet.

#### Scenario: Auswahl mit und ohne Bild
- **GIVEN** eine Übung mit und eine ohne Zeichnung in den Treffern
- **WHEN** die Übungsauswahl sie anzeigt
- **THEN** trägt nur die erste ein Standbild, und beide Titel beginnen an derselben Stelle

#### Scenario: Superset
- **GIVEN** die Auswahl steht im Superset-Modus
- **WHEN** eine Übung mit Zeichnung gewählt ist
- **THEN** steht das Standbild links vom Haken

### Requirement: Geprüfte Zuordnung der Zeichnungen

Eine Zeichnung SHALL nur zu einer Übung gehören, wenn Gerät, Griff, Position und Bewegungsrichtung einzeln geprüft übereinstimmen; im Zweifel MUST sie fehlen. Die Zuordnung MUST über die dauerhafte ID der Katalogübung laufen, nicht über den Namen. Eigene Übungen MUST NOT eine Zeichnung zeigen. Nach dem Zusammenführen gilt die Zielübung.

#### Scenario: Griff weicht ab
- **GIVEN** die Quelle nennt eine Zeichnung „barbell-row“, sie zeigt aber Rudern im Untergriff
- **WHEN** der Nutzer „Langhantelrudern“ und „Langhantelrudern im Untergriff“ ansieht
- **THEN** zeigt nur „Langhantelrudern im Untergriff“ die Zeichnung

#### Scenario: Eigene Übung mit gleichem Namen
- **GIVEN** eine eigene Übung „Bankdrücken (Langhantel)“
- **WHEN** sie in der Übungsauswahl erscheint
- **THEN** zeigt sie kein Standbild

### Requirement: Herkunft und Lizenz der Zeichnungen

Die App SHALL nur Zeichnungen mit belegter Herkunft und Lizenz ausliefern. Die Seite „Lizenzen“ SHALL Everkinetic, Bryl Lim, CC BY-SA 4.0 mit Link, Quelle, Änderungen und das Recht nennen, die Zeichnungen unter dieser Lizenz weiterzugeben. Die Dateien MUST unverschlüsselt und lesbar im App-Paket liegen und genau einen Pfad ohne Skripte, Verweise oder eingebettete Inhalte enthalten.

#### Scenario: Lizenzen
- **GIVEN** der Nutzer öffnet im Kontobereich „Lizenzen“
- **WHEN** er den Eintrag zu den Übungszeichnungen ansieht
- **THEN** stehen dort Urheber, „CC BY-SA 4.0“, Quelle, Änderungen und der Hinweis zur Weitergabe
