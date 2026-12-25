## MODIFIED Requirements

### Requirement: Datenschutz der Live Activity

Die Detailanzeige ist standardmäßig aktiv und SHALL Trainingstitel, aktuelle Übung, Position des als Nächstes anstehenden Satzes und, sofern vorhanden, dessen Zielwert aus der Vorwertquelle zeigen – auch während einer Pause. Von Ist-Werten erscheinen nur die Startwerte der Bedienzeile für diesen Satz, nie bereits erfasste Sätze als solche. Ist sie abgeschaltet, DÜRFEN Systemflächen nur Trainings-/Pausenstatus und Zeiten zeigen und keine Bedienzeile.

#### Scenario: Übung nach erfasstem Satz
- **GIVEN** Standardeinstellung, Training „Pull“, Latzug mit drei Sätzen, der erste ist erfasst
- **WHEN** das iPhone gesperrt wird, mit oder ohne laufende Pause
- **THEN** zeigt die Live Activity „Latzug“, „Satz 2 von 3“, den Zielwert des zweiten Satzes aus dem letzten Training (z. B. „Ziel 60 kg × 10“) und die Zeit

#### Scenario: Details abgeschaltet
- **GIVEN** der Nutzer hat „Details auf Sperrbildschirm“ abgeschaltet
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity nur „Training“ bzw. „Pause“ und die Zeiten, ohne Übungsnamen und ohne Zielwerte

#### Scenario: Detailfreigabe aktiv
- **GIVEN** die Detailanzeige ist aktiv und der Nutzer trainiert Latzug im Training „Pull“ im ersten von drei Sätzen
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity „Pull“, „Latzug“, „Satz 1 von 3“ und die Zeit; ohne Vorwert erscheint kein Zielwert

#### Scenario: Antippen der Live Activity
- **GIVEN** eine Live Activity eines anderen, inzwischen abgemeldeten Kontos
- **WHEN** der Nutzer sie antippt
- **THEN** öffnet die App den aktuellen Zugangspfad, zeigt keine Daten des alten Kontos und führt keine Mutation aus

#### Scenario: Details abgeschaltet ohne Bedienzeile
- **GIVEN** „Details in Live-Aktivität“ ist aus und ein Satz ist offen
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity weder Werte noch Tasten

### Requirement: Live-Activity-Layout

Die Sperrbildschirm-Karte SHALL in Hell und Dunkel ein dunkles Anzeigefenster sein und ohne Abschneiden in die von iOS erlaubte Höhe passen: oben App-Icon und Trainingstitel, in der Pause rechts die Trainingszeit; darunter links Pause mit Balken in Signalfarbe, sonst Trainingszeit, rechts Übung, Satzposition mit Satzquadraten und Zielwert; unten die Bedienzeile, sonst „Übung x/y“. Die kompakte Dynamic Island zeigt links Pausenring oder Icon und rechts Countdown oder Trainingszeit.

#### Scenario: Pause mit Übung
- **GIVEN** Details aktiv, Training „Legs 2“, Beinbeuger mit zwei Sätzen, der erste erfasst, Pause läuft mit 0:32
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte links den Countdown 0:32 groß in Fenstertextfarbe mit Fortschrittsbalken in Signalfarbe und rechts „Beinbeuger - Sitzen“, „Satz 2 von 2“ mit Satzquadraten (erledigt in Signalfarbe, aktuell gerahmt, offen in der Steuerfarbe des Fensters) und den Zielwert, sofern vorhanden

#### Scenario: Sperrbildschirm mit Details
- **GIVEN** Detailfreigabe aktiv, Training „Legs 2“, Übung „Beinbeuger - Sitzen“, erster von zwei Sätzen, kein Timer
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte „Legs 2“, die Trainingszeit, „Beinbeuger - Sitzen“ und „Satz 1 von 2“

#### Scenario: Details abgeschaltet
- **GIVEN** Details sind abgeschaltet und eine Pause läuft
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte „Pause“, den Countdown und die Trainingszeit, ohne Übung, Satzposition und Zielwert

### Requirement: Timer automatisch starten

Ist „Timer automatisch starten“ eingeschaltet, SHALL der Timer mit der Vorgabe der vorgewählten Pausenart starten, sobald im aktiven Training ein Satz erfasst wird, bei Tastatureingabe also mit deren Abschluss, und kein Timer läuft oder pausiert ist. Die Einstellung MUST standardmäßig aus sein.

#### Scenario: Satz erfasst mit Automatik
- **GIVEN** „Timer automatisch starten“ ist an, die Vorgabe Normal ist 2:00 und kein Timer läuft
- **WHEN** der Nutzer Gewicht und Wiederholungen eines Arbeitssatzes einträgt und das Feld verlässt
- **THEN** läuft der Timer mit 2:00

#### Scenario: Laufender Timer bleibt
- **GIVEN** „Timer automatisch starten“ ist an und ein Timer läuft mit 0:40 Restzeit
- **WHEN** der Nutzer einen weiteren Satz erfasst
- **THEN** läuft der Timer unverändert weiter

#### Scenario: Keine Pause während der Eingabe
- **GIVEN** „Timer automatisch starten“ ist an, kein Timer läuft und Satz 1 hat 80 kg
- **WHEN** der Nutzer „1“ ins Wdh.-Feld tippt und im Feld bleibt
- **THEN** läuft noch keine Pause und die Tastatur bleibt offen

#### Scenario: Vorige Pause bei angehaltener App abgelaufen
- **GIVEN** „Timer automatisch starten“ ist an, eine Pause lief ab, während iOS die App angehalten hatte
- **WHEN** der Nutzer auf dem Sperrbildschirm „Satz erledigt“ tippt
- **THEN** läuft genau eine neue Pause mit der Vorgabe und ihrer Benachrichtigung

## ADDED Requirements

### Requirement: Bedienzeile der Live Activity

Mit Details und offenem Satz SHALL die Karte und die erweiterte Dynamic Island unten eine Bedienzeile zeigen: je Wert „−“, Wert mit Einheit und „+“, dazu als Signaltaste „Satz erledigt“ (Haken). Ohne vollständige Startwerte MUST dort „Werte in Gainer eintragen“ stehen, ohne offenen Satz „Alle Sätze erledigt“. Ab Schriftgröße XXL entfallen Titelzeile, Zielwert und Balken; die Tasten bleiben. VoiceOver MUST jede Taste mit Wert und Wirkung lesen.

#### Scenario: Kraftsatz in der Pause
- **GIVEN** Details aktiv, Bankdrücken Satz 2 von 4 mit Startwerten 80 kg und 8 Wdh., eine Pause läuft
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte unten „80 Kg“ und „8 Wdh.“ je mit „−“ und „+“ und den Haken, darüber Pause, Übung und Satzposition

#### Scenario: Kein Startwert
- **GIVEN** der nächste offene Satz gehört zu einer Übung, die nie eingetragen wurde
- **WHEN** das iPhone gesperrt ist
- **THEN** steht unten „Werte in Gainer eintragen“ ohne Tasten, und ein Tipp öffnet das Training

#### Scenario: Alle Sätze erledigt
- **GIVEN** der letzte offene Satz ist erfasst
- **WHEN** der Nutzer den Sperrbildschirm ansieht
- **THEN** steht unten „Alle Sätze erledigt“ ohne Tasten

#### Scenario: Große Schrift
- **GIVEN** die Schriftgröße XXL oder größer
- **WHEN** die Karte einen offenen Satz zeigt
- **THEN** sind Übung, Zeit, Satzposition, Werte und alle Tasten ohne Abschneiden sichtbar, Titelzeile, Zielwert und Balken fehlen

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist aktiv und die Karte zeigt 80 kg
- **WHEN** der Fokus auf „−“ beim Gewicht liegt
- **THEN** liest VoiceOver „Gewicht verringern, 80 Kilogramm“
