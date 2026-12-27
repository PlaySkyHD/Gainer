## ADDED Requirements

### Requirement: Messung und Runner-Image bei CI-Laufzeitproblemen im Refinement
Soll ein Issue Laufzeit oder Zuverlässigkeit eines CI-Jobs verbessern, SHALL das Refinement vor `ready` Runner-Image und Version der betroffenen Läufe samt offenen Meldungen in `actions/runner-images` nennen und die Wirkung mit mindestens drei Läufen und Kontrolllauf auf derselben Image-Version gegen eine vorab festgelegte messbare Grenze belegen. Grün allein und Schätzungen SHALL nicht genügen. Wirkt die Änderung erst auf `main`, SHALL die Messung als Nachweis nach Merge gelten.

#### Scenario: Geschätzte Wirkung
- **GIVEN** ein Issue schätzt die Laufzeit eines CI-Jobs nach der Änderung auf 450 bis 600 s, ohne sie gemessen zu haben
- **WHEN** das Refinement die Bereitschaft prüft
- **THEN** ist das Issue nicht `ready`, bis drei Läufe und ein Kontrolllauf auf derselben Image-Version die festgelegte Grenze belegen

#### Scenario: Offene Meldung zum Runner-Image
- **GIVEN** die betroffenen Läufe nennen das Image `xcode-27-arm64` in Version `20261216.0451.1`, und in `actions/runner-images` ist dazu #15553 offen
- **WHEN** das Refinement die Ursache untersucht
- **THEN** hält es Image, Version und Meldung im Issue fest und prüft das Image mit eigenen Läufen als mögliche Ursache

#### Scenario: Wirkung erst auf main
- **GIVEN** eine Änderung wirkt nur bei `schedule`-Läufen auf `main`
- **WHEN** das Refinement die Messung plant
- **THEN** hält es sie als Nachweis nach Merge mit Befehl, Grenze und Vorgehen bei Fehlschlag fest
