# Proposal

## Why

Retro-Vorschläge haben zweimal Verweise auf ein fremdes `SKILL.md` vorgesehen, die gegen die Abhängigkeitsregel der Skill-Schichten verstoßen (#871: Referenzdatei `refinement-readiness.md` → `file-pr/SKILL.md`; #899: L2 `refine-issue` → L3 `refinement`). Erst das Refinement hat das bemerkt. Die Prüfliste in `retro` Schritt 4 verlangt keinen Abgleich mit `layers.json`, und `scripts/check_skill_layers.py` prüft nur Links in `SKILL.md`-Dateien, nicht in Referenzdateien (Issue #955).

## What Changes

- `.agents/skills/retro/SKILL.md` Schritt 4 erhält nach dem Punkt „Put a rule in one file …“ einen Prüfpunkt: Schickt ein Vorschlag Agenten aus einem `SKILL.md` oder einer Referenzdatei unter `.agents/skills/` zu Schritten in einem anderen `SKILL.md`, muss der verlinkende Skill beziehungsweise jeder Skill, der die Referenz verlinkt, das Ziel in `calls` (`layers.json`) führen; sonst kommen die Schritte in eine Referenzdatei. Reine Einordnungsverweise sind kein Aufruf.
- Neue Anforderung in `agent-workflows`.

Non-Goals: kein neuer mechanischer Check für Referenzdateien (Urteilsfrage, `architecture.md` Querverweise); kein Aufräumen bestehender Querverweise (etwa `refinement-readiness.md` → `refinement/SKILL.md`); keine Ergänzung in `refine-issue`.

Security: keine Auswirkung. Breaking Changes: keine. APIs, Datenmodelle und Backend-Komponenten: nicht betroffen. Phase: Agent-Umgebung, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: ADDED „Retro prüft Skill-Schichten bei Verweisen auf SKILL.md“.

## Impact

`.agents/skills/retro/SKILL.md`, `openspec/specs/agent-workflows/spec.md`. Kein Code, keine Abhängigkeiten.
