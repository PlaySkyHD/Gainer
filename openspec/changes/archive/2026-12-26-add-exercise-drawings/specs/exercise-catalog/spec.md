## ADDED Requirements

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
