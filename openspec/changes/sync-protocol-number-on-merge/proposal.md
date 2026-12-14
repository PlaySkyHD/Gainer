# Proposal

## Why

Erhöhen zwei Branches parallel das Sync-Protokoll, bekommt der später gemergte Branch im Merge-Commit eine neue Nummer. In #804 (13 → 14, Merge `a74c1031`) und #823 (17 → 18, Merge `e7fab4ec`) blieben dabei alte Nummern in Testnamen, Kommentaren, Spec-Titeln und im eigenen Archiv-Change stehen; jede Stelle musste einzeln gesucht werden (#869). `.agents/instructions/sync.instructions.md` regelt nur das Erhöhen, nicht, wo die Nummer stehen darf und wie man beim Merge umnummeriert. Eine Suche mit `-w` verfehlt Zahlwörter in Namen wie `UnderProtocolSeventeen`.

## What Changes

- `.agents/instructions/sync.instructions.md`: zwei neue Punkte direkt nach „Neue Sync-Ressource ⇒ Protokollversion erhöhen …“.
  - Wo die Zahl steht: nur in den Konstanten `SyncProtocol.<Feature>Version`/`CurrentVersion`, `SyncResourceProtocol.Protocol<Zahlwort>`/`CurrentVersion` (samt `SyncContractTests.CoreProtocolNumbersMatchTheContract`) und `nativeSyncProtocolVersion`. Neue Tests nehmen Konstanten, für die ältere App `<Feature>Version - 1`, ohne Zahl im Namen; neue Spec-Anforderungen ohne Zahl im Titel.
  - Umnummerieren beim Merge: `git grep`-Befehl nach N und N-1 als Ziffer und Zahlwort (ohne `-w`) in den eigenen Dateien und Prüfregel (eigene Version anpassen, ältere App, andere Ressourcen und fremde Archiv-Changes unverändert).
- Spec `agent-workflows`: neue Anforderung „Sync-Protokollnummer beim Merge“.

Non-Goals: kein Umbenennen bestehender Testnamen, Spec-Titel oder `Protocol<Zahlwort>`-Konstanten; keine Änderung an `offline-sync`, `ai-connector`, `refinement-readiness.md` oder `pr-delivery`; keine automatische Prüfung. MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, kein Verhalten ändert sich.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zur Sync-Protokollnummer beim Erhöhen und beim Merge.

## Impact

Nur Agent-Instruction und Spec. Keine APIs, Datenmodelle, App- oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
