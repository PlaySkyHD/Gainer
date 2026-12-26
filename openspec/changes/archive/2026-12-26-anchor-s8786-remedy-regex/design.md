# Design

## Context

`RedosFinder` aus `sonar-regex-parsing` 2.35.0.15509 meldet `\s+(\S.*)` bei Teilsuche (`search`, `sub`, `split`, `findall`), nicht bei `match` und `fullmatch`. `^\s+(\S.*)` meldet er bei keinem Aufruf. Die Tabelle des Laufs über alle Abhilfen und Vorbilder des Eintrags steht in #1273.

## Decisions

- **Anker im Beispiel:** `^` ist bei jedem Aufruf befundfrei und ändert bei `match` und `fullmatch` das Ergebnis nicht.
- **Verworfen: Bedingung „mit `fullmatch`, bei `search` mit `^` davor“.** Sie ließe `match`, `sub`, `split` und `findall` offen und verlängerte den Text.
- **Vorbilder `_HEADING` und `_BULLET` bleiben:** Sie beginnen nicht mit einem offenen Quantor und sind bei jedem Aufruf befundfrei.
- **`subn` nicht ergänzt:** Kein Python-Skript im Repository benutzt es.

## Risks

- Mit `^` trifft die Regex nur am Anfang des Texts oder mit `MULTILINE` am Zeilenanfang. Das Beispiel zeigt die Einrückung einer Zeile, dort ist das gewollt.
