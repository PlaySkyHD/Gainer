# Proposal

## Why

Bei #654 (PR #667) erhielt die neue Sync-Ressource `TrainingRestSettings` je Speicherung einen eigenen Outbox-Eintrag, wie das Nutzerprofil. `.agents/instructions/sync.instructions.md` verlangt ohne Einschränkung „Ein wartender Stand je Ressource“, der Code fasst aber nur Typen aus `forceableAggregateTypes` (`apps/mobile/lib/data/repositories/sync/local_conflict_recovery.dart`, genutzt in `LocalSyncStore._coalescingTail`) zusammen. Die Regel nannte weder diese Bedingung noch die Pflicht, eine Ausnahme in der Spec `offline-sync` festzuhalten; so kam eine Abweichung zwischen Spec und Code in den Merge (Folge-Issue #668, Issue #669).

## What Changes

- `.agents/instructions/sync.instructions.md`, erste Regel: Zusammenfassen gilt für Typen in `forceableAggregateTypes`. Ein neuer Typ, dessen Mutationsbody der Arbeitskopie entspricht, kommt in diese Menge (Kriterium aus dem Kommentar über der Menge; schaltet auch das Erzwingen frei). Jeder Typ außerhalb (etwa Body nur mit geänderten Feldern wie `user-profile`, aber auch Körperziel, wiederverwendbare Mahlzeit, Zielplan) wartet je Änderung einzeln, und der Change ergänzt diese Ausnahme in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“.
- Neue Anforderung in `agent-workflows` und Strukturtest `tests/skills/test_sync_instructions.py`.
- Entscheidung: kein design.md; eine Regelzeile an einer Stelle. Verworfen: eine Kopie der Regel in `mobile.instructions.md` (Dopplung) und eine automatische Prüfung, ob die Spec jeden nicht zusammengefassten Typ nennt (Spec nennt Fachbegriffe, keine Codetypen; Abgleich bleibt Review).
- Non-Goals: keine Änderung an Sync-Code, an `forceableAggregateTypes` oder an der Spec `offline-sync` (die Spec-Lücke zu den Pausenvorgaben behebt #668).
- Security: keine Auswirkungen. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Umgebung, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Geltungsbereich der Sync-Regel „Ein wartender Stand je Ressource“.

## Impact

- Betroffen: `.agents/instructions/sync.instructions.md` (über `.claude/rules/sync.md` verlinkt), `tests/skills/test_sync_instructions.py`.
