## ADDED Requirements

### Requirement: Druck-Feedback

Jedes tippbare Element MUST beim Aufsetzen des Fingers sichtbar reagieren, nicht erst beim Loslassen: Zeilen heben sich grau hervor, Buttons und Tabs werden blasser, Kacheln geben leicht nach. Gleitet der Finger weg oder beginnt ein Scrollen, MUST die Rückmeldung ohne Aktion verschwinden. Bei reduzierter Bewegung SHALL nur Farbe und Deckkraft wechseln.

#### Scenario: Zeile beim Drücken
- **GIVEN** eine tippbare Zeile in den Einstellungen
- **WHEN** der Nutzer den Finger auflegt und noch nicht loslässt
- **THEN** ist die Zeile grau hervorgehoben und die Hervorhebung blendet nach dem Loslassen aus

#### Scenario: Wegziehen bricht ab
- **GIVEN** der Nutzer drückt auf eine Zeile
- **WHEN** er den Finger wegzieht und loslässt
- **THEN** verschwindet die Hervorhebung und die Aktion wird nicht ausgelöst

#### Scenario: Kachel bei reduzierter Bewegung
- **GIVEN** in iOS ist „Bewegung reduzieren“ aktiv
- **WHEN** der Nutzer eine Kachel im Kontext-Sheet drückt
- **THEN** wird sie blasser statt kleiner

### Requirement: Bestätigung, Fehler und Haptik

Das Ergebnis einer Aktion SHALL kurz bestätigt werden (Pille oben, Haptik, VoiceOver-Ansage), Fehler MUST sichtbar und angesagt werden. Haptik SHALL nur für bedeutsame Momente erfolgen: Auswahl, Bestätigen, Löschen, Erfolg, Warnung und Fehler.

#### Scenario: Bestätigung einer Aktion
- **GIVEN** eine Aktion ist erfolgreich abgeschlossen
- **WHEN** der Screen sie bestätigt
- **THEN** erscheint oben kurz eine Pille mit Haken und Text, das Gerät gibt eine leichte Haptik, VoiceOver sagt den Text an und die Pille verschwindet nach etwa 1,5 Sekunden von selbst

#### Scenario: Fehler wird angesagt
- **GIVEN** VoiceOver ist aktiv
- **WHEN** eine Fehlermeldung erscheint
- **THEN** sagt VoiceOver sie sofort an und das Gerät gibt die Fehler-Haptik

### Requirement: Kopieren mit Bestätigung

Kopieren in die Zwischenablage MUST immer bestätigt werden: mit „Kopiert“ in der Zeile oder als kurze Pille, mit leichter Haptik und VoiceOver-Ansage. Scheitert das Kopieren, MUST „Kopieren fehlgeschlagen“ erscheinen. Eine Kopierzeile SHALL nach zwei Sekunden in ihren Ruhezustand zurückkehren, ohne dass sich das Layout verschiebt.

#### Scenario: Einladungslink kopieren
- **GIVEN** der Betreiber hat einen Einladungslink erstellt
- **WHEN** er „Einladungslink kopieren“ antippt
- **THEN** liegt der Link in der Zwischenablage, die Zeile zeigt einen Haken und „Kopiert“, VoiceOver sagt „Kopiert“ an und nach zwei Sekunden zeigt die Zeile wieder das Kopiersymbol

#### Scenario: Kopieren scheitert
- **GIVEN** das System verweigert die Zwischenablage
- **WHEN** der Nutzer die MCP-Adresse antippt
- **THEN** zeigt die Zeile „Kopieren fehlgeschlagen“ statt „Kopiert“ und VoiceOver sagt den Fehler an

#### Scenario: Übergabedaten kopieren
- **GIVEN** der Nutzer bestätigt „Übergabedaten kopieren“
- **WHEN** das Paket in der Zwischenablage liegt
- **THEN** erscheint oben kurz „Kopiert“

### Requirement: Zustände von Listenzeilen

Eine Zeile, die im aktuellen Zustand nicht bedienbar ist, MUST blass erscheinen und für VoiceOver als deaktiviert gelten. Destruktive Zeilen wie „Abmelden“ SHALL rot sein, ausgewählte Zeilen in Auswahllisten zeigen einen Haken und gelten für VoiceOver als ausgewählt. Eine Zeile mit Schalter MUST für VoiceOver ein Element mit dem Titel sein.

#### Scenario: Deaktivierte Zeile
- **GIVEN** das Gerät ist offline
- **WHEN** die Zeile „Jetzt synchronisieren“ angezeigt wird
- **THEN** ist sie blass, reagiert nicht auf Antippen und VoiceOver nennt sie gedimmt

#### Scenario: Schalter mit Titel
- **GIVEN** VoiceOver ist aktiv
- **WHEN** der Nutzer eine Zeile „Erinnerungen“ mit Schalter fokussiert
- **THEN** sagt VoiceOver Titel und Schalterzustand als ein Element an

## MODIFIED Requirements

### Requirement: Listenzeilen und Gesten

Listeneinträge SHALL per Antippen geöffnet, per Wischen nach links nach Bestätigung gelöscht und per langem Drücken mit einem Kontext-Sheet bedient werden. Inline-Textbuttons wie „Nach oben“, „Nach unten“ oder „Entfernen“ MUST NOT in Listenzeilen erscheinen. Löschen per Wischen und langes Drücken MUST auch mit VoiceOver als benannte Aktion erreichbar sein.

#### Scenario: Lebensmittel löschen
- **GIVEN** ein Lebensmitteleintrag in einer Mahlzeit
- **WHEN** der Nutzer ihn nach links wischt und „Löschen“ bestätigt
- **THEN** wird der Eintrag entfernt; bei „Abbrechen“ bleibt er unverändert

#### Scenario: Kontext-Sheet
- **GIVEN** ein Lebensmitteleintrag
- **WHEN** der Nutzer lange darauf drückt
- **THEN** öffnet ein Sheet mit dem Namen als Titel und den Aktionen des Eintrags, Löschen rot

#### Scenario: Reihenfolge ändern
- **GIVEN** eine Mahlzeit mit mehreren Einträgen
- **WHEN** der Nutzer „Verschieben“ wählt
- **THEN** öffnet ein Neuordnen-Sheet mit Ziehgriffen, das die neue Reihenfolge speichert

#### Scenario: Löschen mit VoiceOver
- **GIVEN** VoiceOver ist aktiv und ein Passkey steht in der Liste
- **WHEN** der Nutzer auf der Zeile die Aktion „Entfernen“ wählt und bestätigt
- **THEN** wird der Passkey entfernt wie beim Wischen
