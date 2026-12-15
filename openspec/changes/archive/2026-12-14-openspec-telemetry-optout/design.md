# Design

## Context

Siehe proposal.md – Why. Die CLI liest das Opt-out nur aus Umgebungsvariablen (`OPENSPEC_TELEMETRY`, `DO_NOT_TRACK`, `CI`) oder aus der globalen Nutzerkonfiguration, nicht aus dem Repository (`dist/telemetry/index.js`, `dist/core/version-check.js` in `@fission-ai/openspec` 2.3.0). Aufrufer im Repo: Abschnitt „OpenSpec“ der Review-Instructions, `review_brief.py`, `.githooks/check-openspec.sh` und die CI.

## Goals / Non-Goals

**Goals:**
- Ein einziger Aufrufpfad für Agents und Hooks, der das Opt-out immer setzt.
- Der Pfad funktioniert aus jedem Arbeitsverzeichnis, etwa für die Validierung eines entpackten Merge-Baums in einem Temp-Verzeichnis (#969).

**Non-Goals:**
- CI-Aufruf ändern, generierte `openspec-*`-Skills umschreiben, globale Konfiguration des Nutzers ändern.

## Decisions

- **Wrapper `tools/openspec/openspec.sh` statt Variable in jeder Anleitung.** Agents kopieren den Aufruf aus der Instruction; eine vorangestellte Variable ginge bei jedem frei formulierten Aufruf verloren. Verworfen: projektweite Konfiguration (liest die CLI nicht) und `openspec config set telemetry.enabled false` (ändert die Umgebung außerhalb des Repos).
- **Endung `.sh`**, damit `scripts/lint.sh` (shellcheck) und Sonar ihn als Shell-Skript prüfen.
- **Pfadauflösung über `${BASH_SOURCE[0]}`**, mit `cd` bei leerem `CDPATH` (sonst sucht `cd` einen relativen Pfad zuerst in fremden `CDPATH`-Verzeichnissen und druckt das Ziel), `exec` mit allen Argumenten, damit Exit-Code und Ausgabe der CLI unverändert durchkommen.
- **Nur `OPENSPEC_TELEMETRY=0`**: Die automatische Update-Prüfung folgt demselben Signal, eine zweite Variable ist überflüssig. Ein ausdrückliches `openspec version --check` ist eine gewollte Anfrage und bleibt erlaubt; Agent-Abläufe rufen es nicht auf.
- **CI-Pfadregel verengt:** `scripts/ci_changes.py` nahm ganz `tools/openspec/` vom Backend-Job aus, in dem Sonar läuft. Die Ausnahme gilt jetzt nur für `tools/openspec/package.json` und `package-lock.json` (exakter Pfadvergleich, kein Präfix); eine Änderung am Wrapper löst die Sonar-Analyse aus.
- **Hook behält seine eigene Prüfung** auf die fehlende CLI, damit seine Meldung den Pfad nennt; danach ruft er den Wrapper.

## Risks / Trade-offs

- [Ein Agent ruft die CLI weiter direkt über `node_modules/.bin/openspec` auf] → Instructions und Review-Brief nennen nur noch den Wrapper; `git grep` in `.agents` findet keinen Direktpfad mehr.
- [Ein späteres CLI-Update ändert die Opt-out-Variable] → Der Wrapper-Test prüft nur das Setzen; ein CLI-Update prüft die Variable erneut (außerhalb dieses Changes).
