## ADDED Requirements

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
