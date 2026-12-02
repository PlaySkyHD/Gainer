## ADDED Requirements

### Requirement: Paketprüfung gemeinsam refineter Issues
Werden mehrere Issues gemeinsam refined, SHALL Refinement vor der ersten Bereitschaftsaussage die zurückgelesenen Fassungen aller Paket-Issues gemeinsam auf Widersprüche, gemeinsame Verträge, Randfälle, alte Clients, Offline/Retry, Limits, Agent-Tools, Abhängigkeiten und geteilte Dateien prüfen. Die Regel SHALL nur in `refinement-readiness.md` stehen. Befunde SHALL an der maßgeblichen Stelle eingearbeitet werden; harte Voraussetzungen SHALL von empfohlener Reihenfolge getrennt sein.

#### Scenario: Widerspruch zwischen zwei Issues des Pakets
- **GIVEN** ein Issue des Pakets nutzt eine Leistung, die ein anderes Issue des Pakets liefert, und beide legen sie unterschiedlich oder lückenhaft fest
- **WHEN** Refinement die Bereitschaft des Pakets bewertet
- **THEN** meldet es keines der betroffenen Issues als ready, arbeitet die Entscheidung im liefernden Issue ein, entfernt die abweichende Vorgabe im nutzenden Issue, veröffentlicht beide, liest sie zurück und wiederholt die Paketprüfung.

#### Scenario: Geplante Leistung als weiche Bedingung
- **GIVEN** ein Issue rechnet mit dem Fehlen einer im Paket geplanten Leistung, etwa über einen Fallback „falls vorhanden“ oder einen übersprungenen Test
- **WHEN** die Paketprüfung Abhängigkeiten und Prüfungen bewertet
- **THEN** wird die Leistung als native harte Voraussetzung gespeichert und der Test als Pflicht festgelegt, oder die Unabhängigkeit wird ausdrücklich begründet.

#### Scenario: Einzelnes Issue
- **GIVEN** ein Refinement-Auftrag umfasst nur ein Issue ohne gemeinsam refinete Nachbarn
- **WHEN** Refinement die Bereitschaft bewertet
- **THEN** entfällt die Paketprüfung; die übrigen Readiness-Regeln gelten unverändert.
