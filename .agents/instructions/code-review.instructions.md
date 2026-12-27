---
description: 'Review-Methode für Gainer. Nur für Reviews, nicht beim Programmieren laden.'
applyTo: '**'
excludeAgent: ["coding-agent"]
---

# Code-Review

Antworte auf Deutsch. Prüfe zuerst den Diff, dann den betroffenen Code drumherum.

## Was ein Befund ist

- Fehler im Verhalten, Regressionen, Sicherheitslücken, Datenverlust.
- Verletzte Nutzerisolation oder eine `UserId` aus untrusted Input.
- Sync-Risiken: fehlende Basisversion, nicht idempotente Mutation, falsch gemeldeter Konflikt, Outbox ohne atomaren Fachstand.
- Vertragsbrüche zwischen API, App und `contracts/openapi`.
- Fehlende Tests für neues Verhalten oder einen Bugfix.
- Ein Akzeptanzkriterium des verknüpften Issues, das der Diff nicht oder nur teilweise erfüllt (Schweregrad Wichtig; Ausnahme unter „Schweregrade“).
- Eine neue Ansicht, Kennzahl oder Datenart, die der MCP-Server (`src/Gainer.Api/Mcp/`) nicht liefert, eine Eingabe der App ohne Schreib-Tool, die nicht unter die Ausnahmen in `backend.instructions.md` („MCP-Connector“) fällt, oder Server und App, die dieselbe Kennzahl verschieden rechnen.
- Ein Fix in Repository oder ViewModel, dessen Aufrufer (Controller, Screen) eigene Logik hat und nicht mitgetestet ist. Handelt der Aufrufer bei Erfolg (Sheet schließen, navigieren, bestätigen), muss ein Guard, der still zurückkehrt, das Ergebnis melden (z. B. `Future<bool>`); sonst behandelt die UI ihn als Erfolg.
- Geänderte Datenverarbeitung, bei der weder Issue noch Diff die Prüfung von Datenschutzerklärung und Privacy Manifesten nach [refinement-readiness.md](../skills/refinement-readiness.md#designphase-im-refinement) belegen, oder eine nachweislich falsche Erklärungs- oder Manifestangabe. Kosmetische Manifest-Diffs sind kein Befund.
- Ein Diff, der ändert, was Gainer erfasst, berechnet oder ein MCP-Tool liefert, während ein Skill unter `src/Gainer.Api/Mcp/Skills/` (einschließlich `references/`) oder `GainerMcpGuidance.Instructions` dazu eine nun falsche oder unvollständige Aussage behält. Prüfen mit `git grep -n -i '<Begriff>' -- src/Gainer.Api/Mcp`; Regel: Abschnitt „MCP-Skills“ in [refinement-readiness.md](../skills/refinement-readiness.md#designphase-im-refinement).
- Verstöße gegen `security.instructions.md` und jede Instruction unter `.agents/instructions/`, deren `paths:` eine geänderte Datei trifft.

Kein Befund: Stil, den Formatter oder Analyzer schon prüfen; Refactoring-Ideen ohne konkretes Risiko; spekulative Optimierungen; Hinweise zu Betriebsdokumentation oder Härtung von Infrastruktur außerhalb des Repos, etwa Beispielkonfigurationen in Runbooks, außer sie verletzen eine Zusage aus Spec, Datenschutzseite oder Akzeptanzkriterien.

## Schweregrade

- **Kritisch:** Sicherheit, Datenverlust, falsches Verhalten, Vertragsbruch.
- **Wichtig:** plausibles Risiko für Fehler oder Betrieb, fehlender Test für kritisches Verhalten.
- **Hinweis:** klarer Nutzen, aber nicht nötig für einen sicheren Merge.

Ausnahme: Ein nachgestellter Fehler ist nur ein **Hinweis**, auch bei einem berührten Akzeptanzkriterium, wenn alle drei Punkte belegt sind:

- Die auslösende Eingabe kommt im Repository und in den erwarteten Daten nicht vor; der Befund nennt die Suche.
- Kein Nutzer und kein fremder Client (App, API, MCP, Import, Webhook) kann sie einbringen. Dateien eines Pull Requests zählen nicht dazu: Sie fallen in Review und CI auf.
- Der Code scheitert laut, statt etwas zu übersehen oder Daten zu verändern.

Das Kriterium gilt dann als erfüllt. Fehlt ein Beleg, gilt die Einstufung oben.

## Ausgabe

Befunde nach Schweregrad, je mit Datei und Zeile, konkretem Auslöser („bei Eingabe X passiert Y“) und Richtung für den Fix. Je Befund auch die übrigen Stellen derselben Ursache im Review-Scope nennen, etwa jeden Aufrufer der scheiternden Operation; sie zählen als ein Befund. Bestätigte Fehler von Vermutungen trennen. Ohne Befund das ausdrücklich sagen.

## OpenSpec

- Jeder PR trägt genau einen Change, ohne Ausnahme: auch reine Betriebs-, Deploy-, Backup-, CI-, AppHost-, Skript-, Skill- und Doku-PRs. Betriebsthemen gehören in die Capability `operations`, Agent-Workflows in `agent-workflows`. Ein PR ohne Change ist ein Befund mit Schweregrad **Wichtig**, auch wenn das Issue „Kein OpenSpec-Change“ festhält; eine solche Refinement-Entscheidung ist unzulässig. Automatische Dependabot-PRs fallen nicht unter diese Regel. Andere Regeln verweisen hierher, statt die Regel zu kopieren.
- Die OpenSpec-CLI ist nicht global installiert, sondern gepinnt unter `tools/openspec/` (package.json und Lockfile, dieselbe Version wie der Job `lint` in `.github/workflows/ci.yml`): einmal pro Worktree `npm ci --ignore-scripts --prefix tools/openspec`, dann `tools/openspec/openspec.sh` statt `openspec`. Der Wrapper schaltet die Nutzungsstatistik und die automatische Update-Prüfung der CLI ab. Das gilt auch für Reviewer; „nicht verfügbar“ ist kein Grund, die Spec-Prüfung auszulassen.
- Der Change wird archiviert mit `openspec archive <change> -y`; unter `openspec/changes/` bleibt nichts außerhalb von `archive/`. Danach muss `openspec validate --specs --strict` grün sein (prüft u. a. die Länge von MODIFIED-Anforderungen; die CI tut das ebenfalls).
- Deltas stehen in der passenden fachlichen Spec. `MODIFIED` ersetzt den alten Text vollständig, `REMOVED` löscht ihn.
- Artefakte sind auf Deutsch. Jede Anforderung hat ein Given/When/Then-Szenario, jede Aufgabe einen prüfenden Test.
- Specs und Code müssen übereinstimmen; Zahlen in Beispielen nachrechnen.
