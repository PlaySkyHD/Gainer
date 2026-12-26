## MODIFIED Requirements

### Requirement: Messung und Runner-Image bei CI-Laufzeitproblemen im Refinement
Soll ein Issue Laufzeit oder Zuverlässigkeit eines CI-Jobs verbessern, SHALL das Refinement vor `ready` Image und Version der betroffenen Läufe samt offenen `actions/runner-images`-Meldungen nennen und die Wirkung mit mindestens drei Läufen und Kontrolllauf auf derselben Image-Version gegen eine vorab feste Messgrenze belegen, nicht nur mit Grün oder Schätzung. Wechselt die Lösung das Image, SHALL der Kontrolllauf das bisherige nutzen. Wirkt sie erst auf `main`, gilt der Nachweis nach Merge.

#### Scenario: Geschätzte Wirkung
- **GIVEN** ein Issue schätzt die Laufzeit eines CI-Jobs nach der Änderung auf 450 bis 600 s, ohne sie gemessen zu haben, und wechselt das Image nicht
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

#### Scenario: Lösung wechselt das Image
- **GIVEN** die Lösung stellt `runs-on` eines Jobs auf ein anderes Image um
- **WHEN** das Refinement die Wirkung belegt
- **THEN** laufen mindestens drei Messläufe auf derselben Version des neuen Images und ein Kontrolllauf auf dem bisherigen, alle gegen dieselbe vorab festgelegte Grenze, und das Issue nennt Image und Version jedes Laufs

#### Scenario: Image-Wechsel mit weiterer Änderung
- **GIVEN** die Lösung wechselt das Image und ändert zusätzlich etwas, das der Wechsel nicht erfordert
- **WHEN** das Refinement die Wirkung belegt
- **THEN** misst es die zusätzliche Änderung getrennt mit drei Läufen und Kontrolllauf auf derselben Image-Version
