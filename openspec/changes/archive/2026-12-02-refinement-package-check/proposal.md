## Why
Bei der gemeinsamen Vorbereitung von #407–#424 wurden Issues mehrfach als geklärt beschrieben, obwohl spätere Prüfungen Widersprüche zwischen ihnen fanden: Division durch null bei Halten (#420), fehlende Migrationsregeln zwischen Profil und Seite (#413/#424), eine fehlende Backup-Abhängigkeit (#66/#157) und überspringbare Cardio-Tests (#415/#421). `refinement` prüft jedes Issue einzeln; eine gemeinsame Abschlussprüfung für ein Paket fehlt (Issue #430).

## What Changes
- `refinement-readiness.md` erhält die Regel „Paketprüfung gemeinsam refineter Issues“: Prüfdimensionen, Umgang mit Befunden und Abschlussangaben. Sie ist die einzige Quelle der Regel.
- `refinement` erhält einen zusätzlichen Schritt vor der Bereitschaftsaussage, der auf diese Regel verweist.
- Kein neuer Skill und kein Skript `scripts/refine-issues.py` (Nutzerentscheidung in #430). Zurückschreiben und Rücklesen deckt `refinement` Schritt 7 ab, Abhängigkeiten und Zyklen `link-issue-relations`.
- Der Trockenlauf mit den vier Beispielen steht in `design.md` dieses Changes.

## Capabilities
### New Capabilities
Keine.
### Modified Capabilities
- `agent-workflows`: Paketprüfung vor der Bereitschaft gemeinsam refineter Issues.

## Impact
Nur Skill-Dokumentation und agent-workflows-Spec. Keine Produktänderung, keine Skill-Metadaten oder Aufrufkanten. Issue #430.
