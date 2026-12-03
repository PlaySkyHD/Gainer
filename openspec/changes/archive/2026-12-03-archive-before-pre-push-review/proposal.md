## Why

Bei #535 (PR #555) lief das unabhängige Review vor dem Push, während der OpenSpec-Change noch unter `openspec/changes/<name>/` lag, weil erst `pr-delivery` Schritt 1 archiviert. Der Reviewer meldete nach `code-review.instructions.md` („unter `openspec/changes/` bleibt nichts außerhalb von `archive/`“) die fehlende Archivierung als wichtigen Befund; das kostete eine Triage-Runde (#556). Zudem sieht dieses Review weder den Spec-Sync noch `openspec validate --specs --strict`, an dem etwa zu lange Anforderungen erst scheitern (#563). Die Delivery-Läufe in PR #558, #559 und #564 archivierten deshalb bereits vor dem ersten Review, abweichend von den Skills.

## What Changes

- `implement-issue` committet die Umsetzung und archiviert danach den fertigen Change samt Sync in die Hauptspecs als eigenen Commit und validiert `--specs --strict`, bevor das Review vor dem Push über `code-review` läuft.
- Verlangt eine Nacharbeit Änderungen an Proposal, Design, Spec-Deltas oder Tasks, nimmt `implement-issue` Archivierung und Sync per `git revert` des Archiv-Commits zurück, ändert den aktiven Change und archiviert danach erneut vor dem nächsten Review. Reine Codekorrekturen innerhalb bestehender Tasks lassen das Archiv unverändert. Diese Regel ersetzt den bisherigen Satz zur Nacharbeit auf archivierten Changes.
- `pr-delivery` Schritt 1 prüft Archivierung und Sync und holt nur Fehlendes nach, etwa nach einem Animationsplan; Schritt 2 übernimmt bereits vorhandene Commits; `deliver-issue` Schritt 5 benennt das entsprechend.
- Die Archivierungsregel in `code-review.instructions.md` bleibt unverändert und gilt für jedes Review, auch vor dem Push.

Non-Goals: keine Ausnahme im Reviewer-Brief; keine Änderung an `implement-animation-plan`, dessen Archivierung weiterhin der Aufrufer festlegt; keine Änderung an den generierten `openspec-*`-Skills.

## Capabilities

### Modified Capabilities
- agent-workflows: Archivierung und Spec-Sync vor dem Review vor dem Push, Rücknahme bei Nacharbeit an Planungsinhalten.
