## MODIFIED Requirements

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
