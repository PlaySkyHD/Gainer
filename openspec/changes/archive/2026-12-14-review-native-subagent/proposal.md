# Proposal

## Why

`code-review/SKILL.md` Schritt 2 verlangt für das Claude-Review in T3 immer `delegate_task` und erlaubt den nativen Subagent nur nach `parent_not_active`. Die T3-Orchestrierungsregeln des Hosts bevorzugen für Kind-Arbeit mit demselben Provider das native Subagent-Werkzeug, wenn es das gewählte Modell anbietet. Die Läufe zu #848 (PR #870) und #833 (PR #903) ließen deshalb alle Claude-Runden als nativen Vordergrund-Subagent laufen und mussten das als Abweichung ausweisen. Native Subagents liegen außerdem im Transkript des Threads; `scripts/agent-usage.py` weist ihr Gewicht aus, bei `delegate_task` fehlt diese Zahl (#877). Issue #953.

## What Changes

- `code-review/SKILL.md` Schritt 2: In T3 startet das Claude-Review als nativer Claude-Subagent im Vordergrund ohne Modell-Override, wenn das per Live-Katalog gewählte Claude-Modell das Modell der eigenen Sitzung ist oder `delegate_task` mit `parent_not_active` ablehnt; der Bericht nennt Methode, Modell-ID der Sitzung und Subagent-ID. Sonst bleibt `delegate_task` mit dem Katalogmodell. Der Codex-Task startet zuerst, danach der native Claude-Subagent.
- Schritt 6 und Abschnitt „Zusätzliches Codex-Review“: Jede Folgerunde startet einen neuen Subagent beziehungsweise Task; die Request-ID gilt nur für `delegate_task`. Codex bleibt `delegate_task`; die Triage wartet auf beide Reviews statt auf beide Tasks.
- Abschlussabsatz von `code-review/SKILL.md`: Die Merge-Nachprüfung übernimmt die Abdeckung des Vor-Heads samt Task- beziehungsweise Subagent-ID.
- `deliver-issues/SKILL.md`: Satz zu T3-Review-Runden nennt den nativen Subagent als Regelweg statt als Fallback.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Review-Fallback bei parent_not_active“ wird zu „Claude-Review als nativer Subagent in T3“ mit neuer Wahlregel; „Unabhängiges Claude-Code-Review“ und „Regelabdeckung des unabhängigen Reviews“ und „Merge-Nachprüfung nach Main-Merge“ nennen Task- oder Subagent-ID; „Zusätzliches Codex-Review je Runde“ triagiert nach Abschluss beider Reviews.

## Impact

- Betroffen: `.agents/skills/code-review/SKILL.md`, `.agents/skills/deliver-issues/SKILL.md`, Hauptspec `agent-workflows`. Keine Produktfunktion, keine APIs, keine Daten, keine Skripte.
- Geprüft ohne Änderung: „Brief verbietet Turn-Ende nach Teilskill“ (#864, gilt für den Codex-Task). `review_brief.py` nennt bei der Merge-Nachprüfung bereits „Task- oder Subagent-ID“. Das Codex-Review bleibt `delegate_task` und läuft weiter parallel zum Claude-Review.
- Verworfen: Zuordnung Katalog-ID → Modellalias (`opus`/`sonnet`), weil ein Alias keine Modellversion belegt; immer nativ, weil das die Katalogwahl verlöre.
- Non-Goals: Modellwahl für Recherche-Unteragenten (#900), Codex-Weg.
