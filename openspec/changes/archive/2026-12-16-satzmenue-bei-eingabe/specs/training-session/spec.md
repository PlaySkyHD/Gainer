## ADDED Requirements

### Requirement: Satzmenü bei laufender Eingabe

Tippt der Nutzer die Satznummer, während ein Zahlenfeld im Training den Fokus hat, SHALL sich das Satzmenü öffnen und offen bleiben, auch am letzten Satz einer ganz nach unten gescrollten Übung. Solange es offen ist, MUST das Feld Fokus, Tastatur und Eingabeverbindung behalten. Wählt der Nutzer einen Eintrag, MUST die App zuerst den Text des Feldes speichern und die Tastatur schließen.

#### Scenario: Menü am letzten Satz bei offener Tastatur
- **GIVEN** Satz 1 und 2 von 3 sind erfasst, das Kg-Feld von Satz 3 ist bei offener Tastatur fokussiert und die Liste steht am Ende
- **WHEN** der Nutzer auf die Satznummer „3“ tippt
- **THEN** bleibt das Satzmenü offen, und das Kg-Feld hat weiter Fokus, Tastatur und Eingabeverbindung

#### Scenario: Eintrag beendet die Eingabe
- **GIVEN** im Wdh.-Feld von Satz 3 steht getippt 8 bei offener Tastatur, das Satzmenü von Satz 3 ist offen
- **WHEN** der Nutzer „Dropsatz“ wählt
- **THEN** ist Satz 3 ein Dropsatz mit 8 Wiederholungen, kein Feld hat den Fokus und die Tastatur ist geschlossen

#### Scenario: Menü ohne Auswahl schließen
- **GIVEN** das Kg-Feld von Satz 3 ist fokussiert und das Satzmenü von Satz 3 ist offen
- **WHEN** der Nutzer erneut auf die Satznummer tippt
- **THEN** ist das Menü geschlossen und das Kg-Feld hat weiter Fokus und Eingabeverbindung
