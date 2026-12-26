# Design

## Context

`expected_sonar` lässt jeden Sonar-Job mit `skipped` weg, und `sonar_lines` macht daraus „nicht erwartet“. GitHub überspringt einen Job aber auch, wenn ein Job aus `needs` nicht erfolgreich endet. `if: inputs.sonar` enthält keine Statusfunktion und hebt das nicht auf.

## Goals / Non-Goals

- Ziel: „nicht betroffen“ und „wegen eines gescheiterten Vorgängerjobs nicht analysiert“ im Bericht trennen.
- Kein Ziel: Verdikt, `expected_sonar` oder Workflows ändern.

## Decisions

- **`SONAR_NEEDS` mit Namensanfängen je Projekt:** Backend hängt an „Changed areas“, die App zusätzlich an „Mobile / Flutter tests (shard “. Ein Test gleicht Namen und `needs` mit den Workflows ab.
- **`failed_checks` als Quelle:** Es zählt der jüngste Check je Name, und derselbe Job steht dadurch immer auch unter `action:`. `cancelled` und `timed_out` sind enthalten.
- **Info statt `pending`:** Als `pending` würde der Bericht auf eine Analyse warten, die nie kommt.
- **Zeile je Projekt, sobald eines `unknown` ist:** `Sonar: not expected` gilt für alle Projekte und wäre dann falsch.
- **Verworfen, nur die Flutter-Shards zu prüfen:** Ein gescheitertes „Changed areas“ hat dieselbe Wirkung auf beide Projekte.

## Risks / Trade-offs

- [Forks und Dependabot ohne Sonar-Token zeigen bei rotem Shard ebenfalls `unknown`] → vorsichtige Auskunft; der PR ist ohnehin blockiert.
- [Ein ganz abgebrochener Lauf direkt nach „Changed areas“ zeigt weiter `not expected`] → an den Checks nicht unterscheidbar; das Verdikt bleibt `action needed`, und die Zeile für alle Projekte gilt nur mit `ready` als Beleg.
