# Proposal

## Why

In PR #713 (Issue #711) meldete Sonar trotz grüner lokaler Prüfung zweimal S107 (mehr als 7 Parameter): erst am privaten Konstruktor und an `NutritionEntryInput.Create` im Backend, danach an drei Dart-Funktionen der App. Ein zusätzliches optionales Argument verursachte jeweils eine weitere Fix-, Review- und CI-Runde. Die früh gelesenen Instructions für Backend und App nennen S3776/S3218 bzw. S3776/S3358, aber nicht S107.

## What Changes

- `.agents/instructions/backend.instructions.md`: Der bestehende Sonar-Gate-Punkt nennt S107 mit Grenze 7, auch für explizite private Record-Konstruktoren, die Abhilfe (fachlich bündeln oder `With…`-Methode statt weiteres optionales Argument) und verweist auf die maßgeblichen MCP-/OAuth-Ausnahmen in `.github/workflows/sonar-backend.yml`.
- `.agents/instructions/mobile.instructions.md`: Die Sonar-Liste erhält einen S107-Punkt mit Grenze 7, Hinweis auf benannte und optionale Argumente, Bündelung als Record oder Parameterobjekt und der Klarstellung, dass der lokale S3776-Check keine Parameterzahl prüft.

Non-Goals: kein lokaler S107-Scanner, keine Änderung an `scripts/check_dart_cognitive_complexity.py`, `tools/dart-complexity`, Scanner-Konfiguration oder Quality-Profilen, kein Refactoring bestehender langer Signaturen, keine Kopie unter `.claude`.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung, dass Backend- und Mobile-Instructions Sonar S107 samt Grenze, Abhilfe und bestehenden Ausnahmen nennen.

## Impact

Betroffen sind nur `.agents/instructions/backend.instructions.md` und `.agents/instructions/mobile.instructions.md`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
