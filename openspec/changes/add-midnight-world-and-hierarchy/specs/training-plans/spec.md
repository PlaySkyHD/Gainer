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
