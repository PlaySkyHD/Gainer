## Why

Im Refinement von #598 ließ sich das zentrale Akzeptanzkriterium, ein Live-Lauf eines neuen `workflow_dispatch`-Workflows, erst nach dem Merge prüfen: GitHub startet einen solchen Workflow nur, wenn die Datei auf dem Default-Branch liegt (github/docs `content/actions/how-tos/manage-workflow-runs/manually-run-a-workflow.md` Z. 26). Kein Skill sorgt dafür, dass ein solcher Schritt ausgeführt wird: `pr-delivery` endet mit Merge und Issue-Schließung, `merge-pull-request` verbietet Deployments ohne Auftrag, und `refinement-readiness.md` kennt keine erst nach dem Merge prüfbaren Kriterien. Das Kriterium wird still übersprungen. Issue: #610.

## What Changes

- `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“: neuer Punkt nach dem Punkt zu Fremdwerkzeugen. Ein erst nach dem Merge prüfbares Akzeptanzkriterium wird als **Nachweis nach Merge** mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag festgehalten; alles andere wird vor dem Merge geprüft.
- `.agents/skills/pr-delivery/SKILL.md`: neuer Schritt 9 nach dem Merge-Schritt. Enthält das Issue einen Nachweis nach Merge, führt pr-delivery ihn direkt nach bestätigtem Merge aus, hält das Ergebnis mit Run-URL als Issue-Kommentar fest und meldet es im Abschluss. Bei Fehlschlag kein Reopen ohne Auftrag; der Befund geht als Blocker an den Aufrufer. Der bisherige Schritt 9 (Parent-Prüfung) wird Schritt 10.
- `.agents/skills/merge-pull-request/SKILL.md`: Der Satz „Kein Deployment auslösen …“ erhält den Zusatz, dass ein im Issue festgehaltener Nachweis nach Merge kein Deployment ist und pr-delivery ihn ausführt.
- `.agents/skills/issue-lifecycle.md`, Zeile „Gemergt, sämtliche Akzeptanzkriterien erfüllt“: Hinweis, dass ein Nachweis nach Merge nach der Schließung folgt; den Fehlschlag regelt pr-delivery Schritt 9 (das geschlossene Issue bleibt unverändert, Fehlschlag im Kommentar und Laufdatensatz).
- `.agents/skills/deliver-issue/SKILL.md`, Schritt 5: Der Nachweis gehört zum Auftrag; sein Ergebnis mit Run-URL steht im Bericht, bei Fehlschlag `merged` und `blocked` getrennt und kein `delivered`.
- Der Nachweis prüft nur: deployt, veröffentlicht oder ändert er Daten, braucht er weiterhin einen gesonderten Auftrag (`merge-pull-request`, `pr-delivery` Schritt 9, `refinement-readiness.md`). Nach einem Fehlschlag entfällt die Parent-Prüfung in Schritt 10.
- Die Verweise sind Dokumentverweise, keine neuen Skill-Kanten; `layers.json` und `docs/skill-graph.html` bleiben unverändert.

Non-Goals: kein Reopen-Automatismus, keine neue GitHub Action, keine Änderung an Deployment-Regeln. Keine Breaking Changes, keine Security-Auswirkung, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Umgebung, keine Phase der Produkt-Kernjourney.

## Capabilities

### New Capabilities

_Keine._

### Modified Capabilities

- `agent-workflows`: neue Anforderungen „Nachweis nach Merge im Refinement“, „Nachweis nach Merge in der Delivery“ und „Nachweis nach Merge im Delivery-Abschluss“.

## Impact

- Dateien: `.agents/skills/refinement-readiness.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/merge-pull-request/SKILL.md`, `.agents/skills/issue-lifecycle.md`, `.agents/skills/deliver-issue/SKILL.md`.
- Spec: `openspec/specs/agent-workflows/spec.md`.
