## Why

#561 hat in `run-with-retro` Schritt 2 festgelegt, dass der Zielskill über den Skill-Mechanismus der Laufzeit aufgerufen wird. Der zweite Satz von Schritt 2 für den Pfad „rohe Idee → refinement“ sagt aber weiterhin „führe zuerst create-idea aus“. Die Aufrufregel davor gilt nur für „den Zielskill“; create-idea, dessen Retro und refinement sind in diesem Pfad weitere Aufrufe. Damit bleibt dort dieselbe Mehrdeutigkeit, die bei #560 zum bloßen Lesen von `create-idea/SKILL.md` führte. Review vor dem Push und Gitar meldeten das in PR #570 übereinstimmend (#571).

## What Changes

- `run-with-retro` Schritt 2: Der zweite Satz wird ersetzt durch „Soll refinement eine rohe Idee bearbeiten, rufe auf dieselbe Weise zuerst create-idea auf, danach dessen Retro und anschließend refinement mit der bestätigten Issue-URL.“ Der übrige Text von Schritt 2 bleibt unverändert.
- Keine laufzeitspezifischen Toolnamen.
- Die Pflicht für den Ideenpfad steht als eigene ADDED-Anforderung neben „Zielskill-Aufruf in run-with-retro“, statt diese zu verlängern (Regel aus implement-issue Schritt 2).

Non-Goals: keine Änderung an anderen Skills, an den Schichtmetadaten oder an layers.json.

## Capabilities

### Modified Capabilities
- agent-workflows: run-with-retro ruft im Ideenpfad create-idea, dessen Retro und refinement ebenfalls über den Skill-Mechanismus der Laufzeit auf.
