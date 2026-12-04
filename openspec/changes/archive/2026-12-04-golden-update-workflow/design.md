## Context

Das refinete Issue #598 belegt das Verhalten der Fremdwerkzeuge (Flutter 3.47.7, `actions/upload-artifact` v7.0.2, `gh run download`, `workflow_dispatch`). Kernpunkte: `--update-goldens` schreibt jede PNG neu; der CI-Vergleich besteht auch bei pixelgleichen, byte-verschiedenen PNGs; `flutter_test_config.dart` kann den Comparator ersetzen; bei genau einem Verzeichnispfad ist dieses Verzeichnis die Artefakt-Wurzel; `gh run download` überschreibt keine Dateien.

## Goals / Non-Goals

**Goals:**
- Ein Agent ohne x86-64-Linux erhält genau die neuen oder geänderten Goldens als Artefakt.
- Lokales `--update-goldens` auf x86-64-Linux schreibt ebenfalls nur neue oder geänderte PNGs.

**Non-Goals:**
- PR-Trigger, Commit durch den Workflow, Aufräumen verwaister PNGs, Nachholen des Goldens aus #596.

## Decisions

1. **Schreibentscheidung im Comparator.** `ChangedOnlyGoldenComparator extends LocalFileComparator` überschreibt `update`: Existiert die Referenz und akzeptiert der Vergleich (`compareLists`) die neuen Bytes, wird nicht geschrieben. Eine nicht lesbare Referenz (Dekodierfehler) wird neu geschrieben. Die Toleranz ist ein optionaler Konstruktorparameter `maxDiffPercent` (Standard 0). Bei 0 delegiert `compare` an `LocalFileComparator.compare`, das Verhalten bleibt also gleich; mit Toleranz übernimmt die Klasse die bisherige Logik von `_TolerantComparator`. `_TolerantComparator` bleibt als dünne Unterklasse mit `maxDiffPercent: 0.01`. So gilt überall: geschrieben wird genau dann, wenn `compare` scheitern würde. Verworfen: Pixelvergleich im Workflow per ImageMagick/Pillow (nicht zugesichert, andere Vergleichslogik) und reines `--update-goldens` plus `git status` (byte-verschiedene, pixelgleiche PNGs).
2. **Aktivierung.** `apps/mobile/test/flutter_test_config.dart` ersetzt in `testExecutable` einen vorhandenen `LocalFileComparator` durch `ChangedOnlyGoldenComparator` mit derselben Testdatei-URI (aus `basedir`). Andere Comparators bleiben unangetastet. `test/zz_preview/` von `tool/preview_goldens.sh` hat eine eigene, näher liegende Konfiguration.
3. **Staging-Skript.** `scripts/stage_changed_goldens.py <ziel>` aus der Repository-Wurzel: Kandidaten über `git ls-files -z --modified --others --exclude-standard -- ':(glob)apps/mobile/test/**/goldens/*.png'` mit festen Argumenten (Sonar S8705), gelöschte Pfade überspringen, Kopie mit Pfad relativ zu `apps/mobile/`, Liste auf stdout, Exit 0 auch ohne Treffer.
4. **Workflow.** Checkout ohne `ref:` (auslösender Ref), daher greift die Regel zu variablen Refs mit main-Cache (#594) nicht. Upload mit genau einem Pfad `${{ runner.temp }}/goldens`, damit die Wurzel dieses Verzeichnis ist.

## Risks / Trade-offs

- Ein Live-Lauf ist erst nach dem Merge möglich (`workflow_dispatch` braucht die Datei auf dem Default-Branch); Nachweis nach dem Merge laut Issue #598 (AK 6) in `pr-delivery`, nicht als Task.
- `compareLists` dekodiert bei abweichenden Bytes beide PNGs; das kostet beim Update etwas Zeit, nur im Update-Modus.
