# Proposal

## Why

Seit `AnalysisLevel latest-recommended` (#938, PR #939) stehen CA1822, CA1859, CA1861 und CA1869 schon in der SDK-Datei `analysislevel_10_recommended.globalconfig` auf `warning`. Die Einzelliste in `.editorconfig`, `backend.instructions.md` und der Spec ist daher wirkungslos. Ihr Satz „Weitere Analyzer-Regeln, die Sonar meldet, dort ergänzen“ führte im Refinement von #860 dazu, CA1826 nachtragen zu wollen, obwohl die Regel schon aktiv war (#954).

## What Changes

- `.editorconfig`, Abschnitt `[*.cs]`: Die vier Zeilen `CA1822`, `CA1859`, `CA1861` und `CA1869` entfallen. Der Kommentar nennt nur noch die MSTest-Regeln, die `latest-recommended` nicht einschaltet. Der Migrationsabschnitt bleibt unverändert.
- `.agents/instructions/backend.instructions.md`, Abschnitt „Code“: `latest-recommended` meldet die von Sonar importierten CA-Regeln, und `.editorconfig` setzt die MSTest-Regeln auf `warning`. Meldet Sonar eine Regel, die der lokale Build nicht meldet, prüft der Agent zuerst die `analysislevel_<n>_recommended.globalconfig` des SDK. Die Instruction nennt dafür den Pfad.
- Spec `agent-workflows`: Die Anforderung „Von Sonar importierte CA-Regeln lokal melden“ ändert sich entsprechend, alle Szenarien bleiben gleich.
- Kein Breaking Change. Der Build meldet weiter dieselben Regeln.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Die Anforderung „Von Sonar importierte CA-Regeln lokal melden“ ordnet die CA-Regeln `AnalysisLevel latest-recommended` zu. `.editorconfig` setzt nur die MSTest-Regeln.

## Impact

- Dateien: `.editorconfig`, `.agents/instructions/backend.instructions.md`, `openspec/specs/agent-workflows/spec.md`.
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Keine Security-Auswirkung.
- Kernjourney: Entwicklungsumgebung, kein Produktverhalten.
- Non-Goals: `Directory.Build.props`, das Analyzer-Paket `SonarAnalyzer.CSharp`, die S-Regeln in `[src/**.cs]`, Sonar-Ausnahmen und der Migrationsabschnitt (#860).
