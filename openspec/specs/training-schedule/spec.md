# training-schedule Specification

## Purpose
Ein datumsgebundener Trainingsrhythmus (Zyklus oder feste Wochentage) bestimmt, welcher Plan an welchem Tag ansteht. Tagesaktionen verschieben, überspringen oder holen Trainings nach.

## Requirements

### Requirement: Rhythmus anlegen

Der Nutzer SHALL genau einen Trainingsrhythmus anlegen, ändern und löschen können. Ein Rhythmus MUST den Modus Zyklus, Feste Tage oder Reihenfolge haben. Im Zyklus und bei festen Tagen ist jeder Slot ein aktiver Plan oder ein Ruhetag, und mindestens ein Slot MUST ein Plan sein. In der Reihenfolge ist jeder Slot ein Plan. Der Editor schließt mit „Sichern“.

#### Scenario: Nur Ruhetage
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer einen Zyklus nur aus Ruhetagen sichern will
- **THEN** ist „Sichern“ deaktiviert und der Editor erklärt, dass mindestens ein Plan nötig ist

#### Scenario: Modus wählen
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer den Modus wählt
- **THEN** stehen „Zyklus“, „Feste Tage“ und „Reihenfolge“ zur Wahl, auch bei größter Schrift ohne abgeschnittenen Text

### Requirement: Modus Zyklus

Ein Zyklus MUST 1 bis 28 Slots in fester Reihenfolge haben. Beim Speichern SHALL der Nutzer wählen, welcher Slot heute ist.

#### Scenario: Zyklus anlegen
- **GIVEN** die aktiven Pläne „Push“, „Pull“ und „Beine“
- **WHEN** der Nutzer den Zyklus `Push · Pull · Beine · Ruhe` speichert und „Push“ als heutigen Slot wählt
- **THEN** zeigt die Vorschau ab heute Push, Pull, Beine, Ruhetag, Push, … an aufeinanderfolgenden Tagen

### Requirement: Modus Feste Tage

Feste Tage MUST genau sieben Slots von Montag bis Sonntag haben.

#### Scenario: Feste Tage anlegen
- **GIVEN** heute ist Mittwoch
- **WHEN** der Nutzer Mo Push, Di Pull, Mi Beine, Do Ruhe, Fr Oberkörper, Sa Unterkörper, So Ruhe speichert
- **THEN** ist heute Beine geplant und am kommenden Montag Push

### Requirement: Gültig ab

Jede Änderung an Modus oder Slots MUST das Gültig-ab-Datum auf den heutigen lokalen Tag setzen und alle Verschiebungen und Ausnahmen verwerfen.

#### Scenario: Rhythmus geändert
- **GIVEN** gestern war Push geplant und wurde verpasst, morgen wurde übersprungen
- **WHEN** der Nutzer heute die Slots ändert und speichert
- **THEN** zeigt gestern kein verpasstes Training und morgen gilt der neue Rhythmus ohne Überspringen

### Requirement: Datumsbezogene Vorschau

Das System SHALL für jeden lokalen Tag ab dem Gültig-ab-Datum bestimmen, welcher Plan oder Ruhetag vorgesehen ist. Im Zyklus ergibt sich der Slot aus dem Abstand zum Ankertag abzüglich aller wirksamen Verschiebungen, modulo Zykluslänge. Bei festen Tagen ergibt er sich aus dem Wochentag. Ein archivierter Plan in einem Slot MUST als Ruhetag behandelt werden, und der Editor weist darauf hin. Vor dem Gültig-ab-Datum MUST das System keine geplanten oder verpassten Trainings anzeigen.

#### Scenario: Zyklus von 8 Tagen über Wochengrenzen
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe · Push · Pull · Beine · Ruhe` beginnt an einem Montag mit Push
- **WHEN** die Vorschau den Dienstag der Folgewoche berechnet
- **THEN** ist dort Push geplant, also einen Wochentag später als in der ersten Woche

#### Scenario: Plan archiviert
- **GIVEN** „Beine“ steht im Rhythmus und wird archiviert
- **WHEN** die Vorschau den Tag mit dem Beine-Slot berechnet
- **THEN** ist der Tag ein Ruhetag und der Rhythmus-Editor markiert den Slot als „Plan archiviert“

### Requirement: Anderes Training ändert den Rhythmus nicht

Ein beendetes Training MUST die Vorschau nicht verändern, auch wenn es aus einem anderen Plan stammt als vorgesehen.

#### Scenario: Beine statt Push
- **GIVEN** heute ist Push geplant und morgen Pull
- **WHEN** der Nutzer heute ein Training aus „Beine“ beendet
- **THEN** bleibt morgen Pull geplant

### Requirement: Rhythmus verschieben

Im Modus Zyklus SHALL der Nutzer ein geplantes Training von heute oder einem späteren Tag um 1 oder 2 Tage verschieben können, sodass dieses und alle folgenden Trainings entsprechend später liegen. Die frei werdenden Tage MUST als „pausiert“ gelten. Im Modus Feste Tage MUST diese Aktion fehlen.

#### Scenario: Um einen Tag verschieben
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe`, heute ist Push geplant
- **WHEN** der Nutzer „Rhythmus verschieben → 1 Tag“ wählt
- **THEN** ist heute pausiert, morgen Push, übermorgen Pull, danach Beine und dann ein Ruhetag

### Requirement: Einzelnes Training verschieben oder überspringen

In beiden Modi SHALL der Nutzer ein geplantes Training von heute oder einem späteren Tag nur für sich auf einen der beiden Folgetage verschieben oder überspringen können. Alle anderen Tage MUST unverändert bleiben. Ein Tag kann dadurch mehrere geplante Trainings haben. Eine Ausnahme gilt nur, solange an ihrem Datum noch derselbe Plan vorgesehen ist. Ändert eine spätere Verschiebung des Rhythmus das, ist die Ausnahme wirkungslos.

#### Scenario: Nur dieses auf morgen
- **GIVEN** feste Tage mit Mo Push, Di Pull, heute ist Montag
- **WHEN** der Nutzer Push auf morgen verschiebt
- **THEN** zeigt Montag „Verschoben auf Di“ und Dienstag hat Push und Pull geplant

#### Scenario: Überspringen
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe`, heute ist Pull geplant
- **WHEN** der Nutzer Pull überspringt
- **THEN** zeigt heute „Übersprungen“ und morgen bleibt Beine geplant

### Requirement: Verpasste Trainings

Ein geplantes Training an einem vergangenen Tag ab dem Gültig-ab-Datum MUST als „verpasst“ gelten, wenn an diesem Tag kein Training beendet wurde. Hat der Nutzer stattdessen ein anderes Training beendet, MUST der Tag „Stattdessen: <Titel>“ zeigen und nicht als verpasst gelten.

#### Scenario: Anderes Training statt Plan
- **GIVEN** gestern war Push geplant
- **WHEN** der Nutzer gestern ein Training „Beine“ beendet hat
- **THEN** zeigt gestern „Stattdessen: Beine“ und keine Markierung für verpasst

### Requirement: Verpasstes nachholen

Für ein verpasstes Training, das höchstens 7 Tage zurückliegt, SHALL der Nutzer „Heute nachholen“ wählen können; das verschiebt nur dieses Training auf heute. Im Modus Zyklus SHALL zusätzlich „Ab heute weiter“ angeboten werden; das verschiebt den Rhythmus ab dem verpassten Tag, sodass das Training heute liegt.

#### Scenario: Nachholen bei festen Tagen
- **GIVEN** feste Tage mit Mo Push, heute ist Mittwoch und am Montag wurde nichts trainiert
- **WHEN** der Nutzer bei Montag „Heute nachholen“ wählt
- **THEN** zeigt Montag „Verschoben auf Mi“ und heute ist zusätzlich Push geplant

#### Scenario: Ab heute weiter im Zyklus
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe`, vorgestern war Push geplant und wurde verpasst
- **WHEN** der Nutzer bei vorgestern „Ab heute weiter“ wählt
- **THEN** ist heute Push, morgen Pull geplant und die beiden Tage davor sind pausiert

#### Scenario: Zu alt zum Nachholen
- **GIVEN** ein verpasstes Training vor 9 Tagen
- **WHEN** der Nutzer den Tag öffnet
- **THEN** wird es als verpasst angezeigt, aber ohne Aktion zum Nachholen

### Requirement: Erfüllung

Ein geplantes Training MUST als erledigt gelten, wenn am selben lokalen Tag ein beendetes, nicht gelöschtes Training aus genau diesem Plan gestartet wurde. Gelöschte Trainings MUST NOT zählen. Cardio-Einheiten erfüllen keinen Plan mit Übungen; für Pläne nur aus Cardio gilt „Cardio-Plan ohne Krafttraining erledigen“.

#### Scenario: Training gelöscht
- **GIVEN** gestern war Pull geplant und ein Pull-Training wurde beendet
- **WHEN** der Nutzer dieses Training löscht
- **THEN** gilt Pull gestern als verpasst

### Requirement: Ausnahme aufheben

Der Nutzer SHALL eine Verschiebung oder ein Überspringen aufheben können, solange der betroffene Tag heute oder später ist. Danach MUST die Vorschau wieder dem Rhythmus ohne diese Ausnahme entsprechen.

#### Scenario: Überspringen aufheben
- **GIVEN** heute wurde Pull übersprungen
- **WHEN** der Nutzer „Aufheben“ wählt
- **THEN** ist heute wieder Pull geplant

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab (Pläne) und die Übersicht SHALL eine Karte für heute zeigen:
- Offenes Training: im Trainings-Tab das Jetzt-Panel mit Kicker „HEUTE“, Plannamen, bis zu drei Übungen des Plans und „Starten“.
- Erledigt: „Heute erledigt: <Plan>“.
- Ruhetag oder pausiert: „Ruhetag“ mit dem nächsten Training und dessen Tag.
- Ohne Rhythmus: „Rhythmus einrichten“.

Die Übungen MUST wie in der Übersicht ermittelt werden; „Starten“ MUST wie aus der Planliste starten.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

#### Scenario: Übungen in der Heute-Karte
- **GIVEN** heute ist Push mit Kniebeuge, Bankdrücken, noch einmal Kniebeuge und einer gelöschten Übung geplant
- **WHEN** der Nutzer im Trainings-Tab die Pläne oder das Tagebuch öffnet
- **THEN** nennt die Karte „Kniebeuge · Bankdrücken“ in Planreihenfolge, ohne Doppelte und ohne die unbekannte Übung

### Requirement: Speichern und Synchronisation

Der Rhythmus MUST offline geändert werden können und als eine Ressource mit Versionsprüfung über den Sync-Vertrag gespeichert werden. Jede Mutation überträgt den vollständigen Stand. Eine wiederholt gesendete Mutation mit derselben Mutation-ID MUST NOT doppelt angewendet werden. Hängt eine Mutation an einem noch nicht gesendeten neuen Plan, MUST der Client den Plan zuerst senden.

#### Scenario: Offline geändert
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer heute überspringt und danach morgen verschiebt
- **THEN** zeigt die App beide Änderungen sofort, die Outbox enthält einen zusammengefassten Stand, und nach Wiederverbindung hat der Server genau diesen Stand

#### Scenario: Veralteter Stand
- **GIVEN** der Server hat den Rhythmus in Version 4
- **WHEN** eine Mutation mit Basisversion 3 eintrifft
- **THEN** meldet der Server einen Konflikt und die App bietet die bestehende Konfliktauflösung an

### Requirement: Serverseitige Prüfung

Der Server MUST eine Mutation ablehnen, wenn ein Slot einen Plan referenziert, der nicht dem angemeldeten Nutzer gehört oder nicht existiert. Dasselbe gilt, wenn die Slot-Regeln verletzt sind oder mehr als 1000 Verschiebungen und Ausnahmen zusammen gespeichert würden.

#### Scenario: Fremder Plan
- **GIVEN** Nutzer A und Nutzer B mit je eigenen Plänen
- **WHEN** Nutzer A einen Rhythmus mit einer Plan-ID von Nutzer B speichert
- **THEN** antwortet der Server mit einem Validierungsfehler und speichert nichts

### Requirement: Rotation entfällt

Die Plan-Rotation MUST vollständig entfernt sein. Mutationen vom Typ `SaveWorkoutRotation` MUST der Server als unbekannte Operation ablehnen. Beim Upgrade MUST die App lokale Rotationsdaten und zugehörige Outbox-Einträge verwerfen, ohne andere Einträge zu verändern.

#### Scenario: Upgrade mit offener Rotations-Mutation
- **GIVEN** auf dem Gerät liegt eine nicht gesendete Rotations-Mutation und eine nicht gesendete Workout-Mutation
- **WHEN** die neue App-Version startet
- **THEN** ist die Rotations-Mutation entfernt und die Workout-Mutation wird normal gesendet

### Requirement: Heute-Karte der Übersicht als Panel

In der Übersicht SHALL die Karte für heute bei offenem Training das Jetzt-Panel sein: Kicker „HEUTE · TRAINING“, Planname groß, bis zu drei Übungen des Plans („Kniebeuge · Bankdrücken · Rudern“) und als einzige Taste die Signaltaste „Training starten“; in Mitternacht dunkel trägt es den Glow. Ruhetag und erledigtes Training („Push · erledigt“ mit Haken-Quadrat) stehen als kompakte Zeile ohne Taste und ohne Glow. Ohne Rhythmus steht die tonale Taste „Rhythmus einrichten“.

#### Scenario: Training starten in der Übersicht
- **GIVEN** heute ist Ganzkörper A mit Kniebeuge, Bankdrücken und Rudern geplant und noch offen
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt das Jetzt-Panel den Kicker „HEUTE · TRAINING“, darunter „Ganzkörper A“, „Kniebeuge · Bankdrücken · Rudern“ und die Signaltaste „Training starten“

#### Scenario: Erledigt in der Übersicht
- **GIVEN** heute wurde Push aus dem Plan beendet
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt das Panel die kompakte Zeile „Push · erledigt“ mit Haken-Quadrat, keine Taste und keinen Glow

### Requirement: Laufendes Training auf der Heute-Karte

Läuft ein Training, SHALL die minimierte Leiste über der Tableiste es mit der Trainingszeit zeigen; die Karte für heute MUST es nur als kurze ruhige Zeile nennen, ohne zweite Zeitanzeige, ohne Taste und ohne Glow: im Trainings-Tab „Läuft: <Titel>“, in der Übersicht unter der Kennung „HEUTE · TRAINING“ „<Titel> · läuft“, je mit dem Zeitzeichen der Leiste. Ein Tipp auf die Zeile MUST das laufende Training öffnen und kein zweites starten.

#### Scenario: Laufendes Training
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Ganzkörper A · läuft“ ohne Trainingszeit und ohne „Fortsetzen“, die Zeit steht nur in der Leiste, und ein Tipp auf die Zeile öffnet das Training

#### Scenario: Laufendes Training in den Plänen
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer im Trainings-Tab die Pläne öffnet
- **THEN** steht oben „Läuft: Ganzkörper A“ ohne Trainingszeit und ohne Taste, und die Leiste zeigt die Zeit

### Requirement: Heute-Karte im Tagebuch

Ist heute ein Training geplant und offen und läuft keines, SHALL die Karte für heute mit „Starten“ auch oben im Tagebuch des Trainings-Tabs stehen.

#### Scenario: Heute-Karte im Tagebuch
- **GIVEN** heute ist Ganzkörper A geplant und noch offen, kein Training läuft
- **WHEN** der Nutzer im Trainings-Tab das Tagebuch öffnet
- **THEN** steht oben die Karte „Heute: Ganzkörper A“ mit „Starten“

### Requirement: Tagesaktionen der Heute-Karte

Gibt es für heute Tagesaktionen, SHALL die Karte in Trainings-Tab und Übersicht oben rechts die Werkzeugtaste „…“ (VoiceOver „Tagesaktionen“) zeigen. Sie MUST direkt an der Taste ein Pull-down-Menü mit den zulässigen Aktionen öffnen, Hinweise als Untertitel, und die gewählte Aktion ohne weiteres Sheet ausführen; „Verschieben…“ führt zur Tagauswahl. Langes Drücken und die VoiceOver-Aktion „Tagesaktionen“ öffnen das Kontext-Sheet.

#### Scenario: Tagesaktionen über den Knopf
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt und „Überspringen“ wählt
- **THEN** öffnet sich kein Sheet mit Titel, und die Karte zeigt „Push: Übersprungen“

#### Scenario: Mehrere Trainings heute
- **GIVEN** heute sind Push und das von gestern verschobene Pull geplant
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** nennt das Menü die Einträge mit ihrem Training, etwa „Push: Überspringen“ und „Pull: Überspringen“

#### Scenario: Langes Drücken
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer die Heute-Karte lange drückt
- **THEN** öffnet sich das Kontext-Sheet mit den Tagesaktionen

### Requirement: Modus Reihenfolge

Eine Reihenfolge MUST 1 bis 28 Pläne des Nutzers in fester Ordnung haben, jeden höchstens einmal, ohne Ruhetage, ohne Anker, ohne Verschiebungen und ohne Ausnahmen. Optional SHALL sie einen Plan „als Nächstes“ und ein Wochenziel von 1 bis 7 Trainingstagen tragen; andere Modi MUST beides leer lassen. Der Server MUST einen Verstoß mit einem Validierungsfehler ablehnen und nichts speichern.

#### Scenario: Reihenfolge anlegen
- **GIVEN** die aktiven Pläne „Ganzkörper A“, „Ganzkörper B“ und „Ganzkörper C“
- **WHEN** der Nutzer die Reihenfolge A, B, C ohne Wochenziel speichert
- **THEN** ist A als Nächstes dran, und kein Tag in Vorschau oder Kalender hat ein geplantes Training

#### Scenario: Plan doppelt
- **GIVEN** der Rhythmus-Editor im Modus Reihenfolge mit Plan A
- **WHEN** der Nutzer einen weiteren Plan hinzufügen will
- **THEN** ist A in der Auswahl nicht noch einmal wählbar, und eine Mutation mit A zweimal lehnt der Server ab

#### Scenario: Fremder Plan als Nächstes
- **GIVEN** Nutzer A und Nutzer B mit je eigenen Plänen
- **WHEN** Nutzer A eine Reihenfolge speichert, deren Plan „als Nächstes“ Nutzer B gehört
- **THEN** antwortet der Server mit einem Validierungsfehler und speichert nichts

#### Scenario: Moduswechsel
- **GIVEN** ein Zyklus mit Verschiebungen und Ausnahmen und beendete Trainings der letzten Woche
- **WHEN** der Nutzer auf Reihenfolge umstellt
- **THEN** entfallen Anker, Verschiebungen und Ausnahmen, und die beendeten Trainings bleiben unverändert

### Requirement: Als Nächstes dran

In der Reihenfolge SHALL höchstens ein aktiver Plan „als Nächstes dran“ sein. Ist ein aktiver Plan „als Nächstes“ festgelegt und gibt es kein danach beendetes Training aus der Liste, MUST er gelten. Sonst gilt der nächste aktive Plan nach dem Plan des zuletzt beendeten Trainings aus der Liste, nach dem letzten wieder der erste; ohne solches Training der erste aktive Plan.

#### Scenario: Ablauf
- **GIVEN** die Reihenfolge A, B, C ohne beendetes Training
- **WHEN** der Nutzer nacheinander A beendet und danach statt B den Plan C
- **THEN** ist zuerst A, dann B und nach C wieder A als Nächstes dran

#### Scenario: Lange Pause
- **GIVEN** die Reihenfolge A, B, C und das letzte beendete Training aus B liegt 90 Tage zurück
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** ist C als Nächstes dran

### Requirement: Maßgebliche Trainings der Reihenfolge

Für „als Nächstes dran“ MUST nur ein beendetes, nicht gelöschtes Krafttraining oder ein erledigter Cardio-Plan aus der Liste zählen, auch vor dem Gültig-ab-Datum oder beliebig lange zurück. Trainings ohne Plan oder aus anderen Plänen MUST NOT zählen. Archivierte Pläne MUST übersprungen werden; ohne aktiven Plan ist nichts dran.

#### Scenario: Plan archiviert
- **GIVEN** die Reihenfolge A, B, C, B ist archiviert
- **WHEN** der Nutzer A beendet
- **THEN** ist C als Nächstes dran

#### Scenario: Freies Training
- **GIVEN** die Reihenfolge A, B, C und zuletzt wurde A beendet
- **WHEN** der Nutzer ein Training ohne Plan beendet
- **THEN** bleibt B als Nächstes dran

### Requirement: Überspringen und als Nächstes festlegen

In der Reihenfolge SHALL die Heute-Karte genau die Tagesaktionen „Überspringen“ und „Als Nächstes festlegen“ anbieten. „Überspringen“ MUST den nächsten aktiven Plan nach dem fälligen festlegen, „Als Nächstes festlegen“ einen gewählten aktiven Plan der Liste. Im Pull-down-Menü der Taste „…“ wirken beide ohne weiteres Sheet. Beide werden wie jede Rhythmusänderung offline gespeichert und synchronisiert.

#### Scenario: Überspringen
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt und „Überspringen“ wählt
- **THEN** nennt der Untertitel vorher „Danach: C“, die Karte zeigt sofort „Als Nächstes: C“, und nach dem Sync zeigt ein anderes Gerät ebenfalls C

#### Scenario: Festlegen im Menü
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** zeigt das Menü unter der Überschrift „Als Nächstes festlegen“ A, B und C mit Haken bei B, keine Aktion „Verschieben“ oder „Nachholen“, und die Wahl von A wirkt sofort

#### Scenario: Kontext-Sheet
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer die Heute-Karte lange drückt oder die VoiceOver-Aktion „Tagesaktionen“ wählt
- **THEN** öffnet sich das Kontext-Sheet mit „Überspringen“ und „Als Nächstes festlegen…“, das wie „Verschieben…“ zur Auswahl der Pläne mit Haken bei B führt

#### Scenario: Festlegung abgelöst
- **GIVEN** die Reihenfolge A, B, C und der Nutzer hat C als Nächstes festgelegt
- **WHEN** er danach ein Training aus B beendet
- **THEN** ist C als Nächstes dran, weil C auf B folgt

### Requirement: Keine Termine in der Reihenfolge

In der Reihenfolge MUST der Rhythmus keinem Tag ein Training zuordnen: kein geplantes, verpasstes, „Stattdessen“-, verschobenes oder übersprungenes Training, auch nicht in der Vorschau. Verschieben, Nachholen und das Verschieben des Rhythmus MUST NOT möglich sein. Beendete Trainings erscheinen wie ohne Rhythmus.

#### Scenario: Ausgefallener Tag
- **GIVEN** die Reihenfolge A, B, C und der Nutzer hat gestern nicht trainiert
- **WHEN** er den Kalender von gestern öffnet
- **THEN** zeigt er kein verpasstes Training

### Requirement: Wochenziel

Mit Wochenziel SHALL die Heute-Karte im Trainings-Tab und in der Übersicht die Zeile „Diese Woche: <n> von <Ziel> Trainingstagen“ (bei Ziel 1 „Trainingstag“) zeigen, ab Erreichen mit Haken, und VoiceOver MUST denselben Text lesen. <n> MUST die lokalen Tage der laufenden Woche von Montag bis Sonntag zählen, an denen mindestens ein Krafttraining beendet wurde, aus beliebigem oder ohne Plan; mehrere Trainings an einem Tag zählen einmal, Cardio zählt nicht. Ohne Wochenziel MUST die Zeile fehlen.

#### Scenario: Fortschritt
- **GIVEN** das Wochenziel 3 und in dieser Woche je ein Training am Montag und zwei am Mittwoch, dazu Cardio am Dienstag
- **WHEN** der Nutzer am Donnerstag den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Diese Woche: 2 von 3 Trainingstagen“

#### Scenario: Neue Woche
- **GIVEN** das Wochenziel 3 und drei Trainingstage in der Vorwoche
- **WHEN** der Nutzer am Montag vor dem Training die Übersicht öffnet
- **THEN** zeigt die Karte „Diese Woche: 0 von 3 Trainingstagen“

### Requirement: Heute-Karte in der Reihenfolge

In der Reihenfolge SHALL die Karte für heute in Trainings-Tab und Übersicht den Plan „als Nächstes“ statt eines Tagesplans zeigen. Ein laufendes Training MUST wie in den anderen Modi Vorrang haben. „Starten“ MUST das Training aus dem Plan genauso starten wie aus der Planliste.

#### Scenario: Als Nächstes starten
- **GIVEN** die Reihenfolge A, B, C, gestern wurde A beendet
- **WHEN** der Nutzer den Trainings-Tab öffnet und „Starten“ tippt
- **THEN** zeigt die Karte vorher „Als Nächstes: B“, und es startet ein Training aus B
- **AND** die Übersicht zeigt dazu das Panel „HEUTE · TRAINING“ mit „Ganzkörper B“, bis zu drei Übungen und der Signaltaste „Training starten“

#### Scenario: Kein aktiver Plan
- **GIVEN** alle Pläne der Reihenfolge sind archiviert
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Kein aktiver Plan im Rhythmus“ mit „Rhythmus bearbeiten“

#### Scenario: Heute erledigt
- **GIVEN** die Reihenfolge A, B, C und heute wurde B beendet
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Heute erledigt: B · Als Nächstes: C“ und keine Taste

### Requirement: Rhythmus nach dem Ende eines laufenden Trainings

Endet ein laufendes Training, SHALL der Trainings-Tab (Pläne) den neuen Stand des Rhythmus ohne Neustart zeigen. Das MUST auch gelten, wenn das Training beim Aufbau des Tabs schon lief.

#### Scenario: Training lief schon beim Aufbau
- **GIVEN** ein Zyklus aus „Push A“ und „Pull B“, und ein Training aus „Push A“ läuft, bevor der Trainings-Tab aufgebaut wird
- **WHEN** der Nutzer das Training beendet
- **THEN** zeigt die Heute-Karte ohne Neustart „Heute erledigt: Push A“

### Requirement: Cardio-Plan ohne Krafttraining erledigen

Ein Plan ohne Übungen MUST als erledigt gelten, sobald an einem lokalen Tag jeder seiner Cardio-Blöcke eine daraus gestartete Einheit hat. Die Einheit, die das erreicht, MUST den Plan dauerhaft tragen; spätere Planänderungen ändern das nicht, ihr Löschen nimmt es zurück. Einheiten ohne Start aus dem Plan MUST NOT zählen. Tagesart und Wochenziel MUST unverändert bleiben.

#### Scenario: Geplanter Cardio-Tag
- **GIVEN** heute ist „Cardio“ mit nur einem Block „Laufen · 30 min“ geplant
- **WHEN** der Nutzer den Block aus dem Plan startet und beendet
- **THEN** zeigt die Karte „Heute erledigt: Cardio“, ohne dass ein Krafttraining entsteht

#### Scenario: Zwei Blöcke
- **GIVEN** ein Cardio-Plan mit zwei Blöcken
- **WHEN** nur eine Einheit daraus beendet ist
- **THEN** ist der Plan noch offen

#### Scenario: Plan mit Übungen
- **GIVEN** heute ist „Push“ mit Übungen und einem Cardio-Block geplant
- **WHEN** der Nutzer nur den Cardio-Block aus dem Plan startet und beendet
- **THEN** bleibt „Push“ offen

#### Scenario: Reihenfolge
- **GIVEN** die Reihenfolge „Push“, „Cardio“, „Pull“, und „Cardio“ ist dran
- **WHEN** der Nutzer alle Blöcke von „Cardio“ aus dem Plan erledigt
- **THEN** ist „Pull“ als Nächstes dran
