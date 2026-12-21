## ADDED Requirements

### Requirement: Akzeptanzkriterien im Review-Brief
Mit `--issue <n>` SHALL `review_brief.py` in jeder Variante direkt nach „Rolle“ einen Abschnitt „Akzeptanzkriterien“ ausgeben: Der Reviewer liest `gh issue view <n> --json body,comments` und bestätigt jedes Akzeptanzkriterium einzeln mit Datei und Zeile oder meldet es als Befund; ein Pauschalsatz genügt nicht. In Merge- oder Fix-Nachprüfung gilt das nur für vom Delta-Scope berührte Kriterien. Das Berichtsformat SHALL je Kriterium eine Zeile verlangen. Ohne `--issue` fehlt der Abschnitt.

#### Scenario: Volle Runde mit Issue
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief mit `review_brief.py --base <basis> --head <head> --level low --issue <n>` erzeugt
- **THEN** folgt auf „Rolle“ der Abschnitt „Akzeptanzkriterien“ mit `gh issue view <n> --json body,comments`, und das Berichtsformat verlangt je Akzeptanzkriterium Datei und Zeile oder einen Befund

#### Scenario: Brief ohne Issue
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief ohne `--issue` erzeugt
- **THEN** enthält der Brief weder den Abschnitt „Akzeptanzkriterien“ noch die Berichtszeile dazu

#### Scenario: Nachprüfung mit Issue
- **GIVEN** ein vollständig geprüfter Vor-Head, eine Prior-Datei und `--issue <n>`
- **WHEN** der Agent den Brief mit gültiger `--merge-of`- oder `--fix-of`-Nachprüfung erzeugt
- **THEN** beschränkt der Abschnitt „Akzeptanzkriterien“ den Abgleich auf vom Delta-Scope berührte Kriterien
- **AND** fällt das Skript auf die volle Runde zurück, verlangt der Abschnitt den Abgleich aller Kriterien
