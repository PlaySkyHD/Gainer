## ADDED Requirements

### Requirement: Zusammenlegen seriell nötiger Paket-Issues
Müssen Paket-Issues wegen derselben zentralen Dateien oder Spec-Anforderung nacheinander geliefert werden, SHALL die Paketprüfung in `refinement-readiness.md` entscheiden, ob sie als ein Issue mit einem Change und einem PR zu liefern sind, und die Entscheidung mit Grund im führenden Issue festhalten. Zusammengelegte Teile SHALL im führenden Issue aufgehen, die übrigen SHALL als Duplikat geschlossen werden; ein PR SHALL genau ein Issue verknüpfen.

#### Scenario: Zwei kleine Regel-Issues an derselben Skill-Datei
- **GIVEN** zwei Paket-Issues ändern dieselbe Skill-Datei, betreffen dieselbe Capability und bleiben zusammen klein
- **WHEN** die Paketprüfung geteilte Dateien bewertet
- **THEN** hält sie die Entscheidung „zusammenlegen“ mit Grund fest, das führende Issue (mit dem gemeinsamen Vertrag, sonst mit der kleinsten Nummer) trägt Scope, Kriterien und Belege beider Issues, und das andere ist mit Verweis als Duplikat geschlossen

#### Scenario: Eigenständige Auslieferung oder zu großer gemeinsamer Diff
- **GIVEN** zwei Paket-Issues teilen zentrale Dateien, aber ein Teil soll eigenständig ausgeliefert werden oder der gemeinsame Diff gefährdet ein vollständiges Review
- **WHEN** die Paketprüfung geteilte Dateien bewertet
- **THEN** hält sie die Entscheidung „getrennt“ mit Grund und eine empfohlene Reihenfolge getrennt von harten Voraussetzungen fest
