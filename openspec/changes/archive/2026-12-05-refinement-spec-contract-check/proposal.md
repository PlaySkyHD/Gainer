# Proposal

## Why

Das Refinement von #637 beschloss „Sicherungen enthalten sie noch bis zu 12 Monate“, nannte aber nur `account-access` und `operations` als Ziel-Capabilities. Die Hauptspec `ios-app` widersprach dem auf `68acde19` in „Pflichtangaben der Datenschutzseite“ (Szenario „Speicherdauer ohne Höchstfrist“) und „Keine überschießenden Aussagen auf der Datenschutzseite“. PR #679 hat das Produkt korrigiert; die Verfahrenslücke bleibt: `refine-issue` verlangt Produzenten, Aufrufer, Verträge, Tests und Existenznachweise, aber keinen Abgleich geänderter Aussagen mit den Hauptspecs aller Capabilities (Issue #680).

## What Changes

- `.agents/skills/refine-issue/SKILL.md`, Absatz „Prüfe den Vorschlag gegen den aktuellen Zielstand …“: nach dem Existenz-/Abhängigkeitscheck („Fehlen sie …“) und vor der Bug-Nachstellung eine Regel zum Abgleich geänderter fachlicher Aussagen und Verhaltensverträge mit den Hauptspecs aller Capabilities (git-grep-Suche, Anforderungen samt Szenarien lesen, Nachweis je widersprechender Anforderung, alle betroffenen Capabilities als Ziele, fehlender Treffer als geprüft, ungeklärter Widerspruch verhindert ready, Delivery validiert nur den Nachweis).
- Non-Goals: keine Änderung an #637, Backup-Regeln, Datenschutzerklärung, Runbook, Produktcode, `ios-app`/`account-access`/`operations` oder dem archivierten Change von #679; keine Suchskripte, keine Exploration in Delivery, keine zweite Regelkopie.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Designphase und belegte Refinement-Bereitschaft“ um den Abgleich geänderter Aussagen mit den Hauptspecs ergänzt; bestehende Szenarien bleiben, vier Prüfbeispiele kommen hinzu.

## Impact

Nur der Regeltext in `refine-issue` und die Hauptspec `agent-workflows`. Keine Produktkomponenten, APIs oder Datenmodelle.
