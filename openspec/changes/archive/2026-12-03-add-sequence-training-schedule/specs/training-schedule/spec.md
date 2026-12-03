## MODIFIED Requirements

### Requirement: Rhythmus anlegen

Der Nutzer SHALL genau einen Trainingsrhythmus anlegen, ändern und löschen können. Ein Rhythmus MUST den Modus Zyklus, Feste Tage oder Reihenfolge haben. Im Zyklus und bei festen Tagen ist jeder Slot ein aktiver Plan oder ein Ruhetag, und mindestens ein Slot MUST ein Plan sein. In der Reihenfolge ist jeder Slot ein Plan.

#### Scenario: Nur Ruhetage
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer einen Zyklus nur aus Ruhetagen speichern will
- **THEN** ist „Speichern“ deaktiviert und der Editor erklärt, dass mindestens ein Plan nötig ist

#### Scenario: Modus wählen
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer den Modus wählt
- **THEN** stehen „Zyklus“, „Feste Tage“ und „Reihenfolge“ zur Wahl, auch bei größter Schrift ohne abgeschnittenen Text

## ADDED Requirements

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

Für „als Nächstes dran“ MUST nur ein beendetes, nicht gelöschtes Krafttraining aus einem Plan der Liste zählen, auch vor dem Gültig-ab-Datum oder beliebig lange zurück. Trainings ohne Plan oder aus anderen Plänen MUST NOT zählen. Archivierte Pläne MUST übersprungen werden; ohne aktiven Plan ist nichts dran.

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
