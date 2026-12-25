## ADDED Requirements

### Requirement: Pause im Widget Heute

An Pausentagen ohne offenes, laufendes oder abgeschlossenes Training SHALL das Widget „Heute“ in jedem Modus „Pause“ als Plan des Tages zeigen. Durch Verschieben frei gewordene Tage MUST „Ruhetag“ heißen. Kalorien, Protein und Wochenfortschritt bleiben unverändert.

#### Scenario: Pause endet ohne geöffnete App
- **GIVEN** eine Pause bis heute, und morgen ist „Beine“ geplant
- **WHEN** das Widget nach Mitternacht ohne geöffnete App neu lädt
- **THEN** zeigt es „Beine“ statt „Pause“
