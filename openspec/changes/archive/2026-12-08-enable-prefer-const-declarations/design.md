# Design

## Context

`flutter analyze --fatal-infos` läuft lokal und in CI über `scripts/Verify-Mobile.ps1`. Die Regel `prefer_const_constructors` ist seit #719 aktiv; die verwandte Regel `prefer_const_declarations` (Dart-Gegenstück zu Sonar `dart:S3962`) fehlt.

## Goals / Non-Goals

**Goals:** Die Regel in der bestehenden Analyzer-Konfiguration aktivieren und den Bestand mechanisch bereinigen.

**Non-Goals:** Neue Prüfskripte, Ausnahmen oder Änderungen an Abhängigkeiten.

## Decisions

- **Regel direkt in `analysis_options.yaml`** statt einer Prosa-Regel oder eines eigenen Skripts: der vorhandene Analyzer-Aufruf deckt S3962 ohne neuen CI-Schritt ab. Vorbild ist #719.
- **Bereinigung mit `dart fix --apply --code=prefer_const_declarations`**: mechanisch und verhaltensgleich, da nur `final` durch `const` ersetzt wird, wo der Initialwert bereits konstant ist. Verbleibende Stellen von Hand umstellen, danach `dart format`.
- **Nebenwirkung von `dart fix` verwerfen:** Der Dry-Run schlägt zusätzlich einen `missing_dependency`-Fix für `pubspec.yaml` vor. Er gehört nicht zum Auftrag; `pubspec.yaml` bleibt unverändert.

## Risks / Trade-offs

- [Kanonisierte Werte ändern Identität] → Betroffen sind nur unveränderliche Werte in Tests; Gleichheit und Darstellung bleiben gleich. Unveränderte Golden-PNGs und die CI-Suite belegen das.
- [Künftige Flutter-Updates finden neue Stellen] → gewollt; der Analyzer meldet sie vor dem Push.
