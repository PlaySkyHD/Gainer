# Design

## Context

`check_lines` liest bei gescheiterten Checks nur `output.title`, sonst `conclusion`. Fehlt eine Konfiguration, nennt der Titel nur das; neue Alerts stehen dann allein in `output.summary` unter „### New alerts in code changed by this pull request“ als Zeilen ` * <Anzahl> <Schweregrad>`. Die Warnung zu fehlenden Konfigurationen kann davor stehen (github/codeql PR 23486).

## Goals / Non-Goals

- Ziel: neue Alerts im Bericht nennen, auch während eine Analyse fehlt.
- Kein Ziel: Verdikt ändern oder Checks mit `neutral` auswerten.

## Decisions

- **Vertrauensgrenze:** `summary` wird nur bei Checks der App `github-advanced-security` gelesen. Ausgegeben wird nur, was als ganze Listenzeile aus ASCII-Ziffern, Leerzeichen und Kleinbuchstaben besteht. Kein Befehl und kein Verdikt leitet sich daraus ab.
- **Abschnitt statt Position:** Gelesen wird von der Überschrift bis zur nächsten Überschrift; die Reihenfolge der Abschnitte ist egal.
- **Immer anhängen:** auch wenn der Titel den Alert schon nennt. Eine Regel ohne Sonderfall, bei mehreren Schweregraden vollständig.
- **App statt Checkname:** gilt damit auch für den Code-Scanning-Check „SonarCloud“ derselben App.
- **`\d` mit `re.ASCII` statt `[0-9]`:** gleiches Verhalten, ohne Befund nach Sonar `python:S6353`.
- **Verworfen, Alerts über `code-scanning/alerts` zu lesen:** zusätzlicher Aufruf und zusätzliche Berechtigung für dieselbe Auskunft.

## Risks / Trade-offs

- [GitHub ändert das Format von `summary`] → Die Meldung bleibt wie bisher, der Check blockiert weiter.
