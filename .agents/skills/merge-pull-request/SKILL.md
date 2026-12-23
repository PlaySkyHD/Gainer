---
name: merge-pull-request
description: Merge einen autorisierten Pull Request nur bei vollständigen grünen Qualitätsbelegen für den aktuellen Head und bestätige Merge und Issue-Schließung.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

# Merge Pull Request

Lies [die Architektur](../architecture.md) und [die Merge-Kriterien](../pr-delivery/references/merge-gate.md). Die Referenz ist ein Datenvertrag, kein Aufruf des L3-Skills. Eingabe: PR, erwartete Head-SHA, Issue und vollständige Review-/CI-/Sonar-/OpenSpec-Belege sowie Merge-Auftrag.

Prüfe unmittelbar vor dem Merge den Remote-Head und alle Kriterien erneut. Bei neuer SHA, unbekannter Mergefähigkeit, Konflikt, ausstehendem Check (ein laufender Gitar-Check zählt nach den Merge-Kriterien nicht) oder fehlender erforderlicher Freigabe zurück zum Aufrufer, ohne Merge. Nutze nur die im Repository erlaubte Merge-Methode; Gainer verwendet Merge-Commit.

Führe `gh pr merge <n> --repo <repo> --merge --match-head-commit <sha>` oder gleichwertige API mit erwarteter SHA aus. Kein Admin-Bypass, keine Branchschutz-Änderung, kein direktes Pushen nach main. Bei unklarer Antwort vor erneutem Versuch den PR-Zustand lesen. Ein autorisierter Delivery-Auftrag reicht, keine erneute Freigabe für denselben Merge verlangen.

Bestätige per GitHub den Zustand `merged`, Merge-SHA und geschlossenen Zustand des verknüpften Issues. Ist das Issue noch offen, den konkreten Grund melden; keine falsche Fertigmeldung. Vor Handback Watch abmelden, T3-PR-Links kontrollieren; ein delegierter Lauf ohne eigenen Thread überlässt beides dem Orchestrator. Liefere PR-URL, geprüfte Head-SHA, Merge-SHA und Issue-Zustand. Kein Deployment auslösen, sofern es nicht gesondert beauftragt ist. Ein im Issue festgehaltener **Nachweis nach Merge** ist nur dann kein Deployment, wenn er ausschließlich prüft (etwa den im PR neu eingeführten Workflow startet) und weder deployt, veröffentlicht noch Daten ändert; ihn führt pr-delivery aus. Löst er `deploy.yml`, TestFlight oder einen anderen Deployment-Weg aus, braucht er einen gesonderten Auftrag.

## Deployment nach Auftrag

- Direkt nach dem Merge auslösen, nicht in einem Warte-Befehl verketten; Hintergrundbefehle sterben mit der Sitzung. TestFlight: `gh workflow run mobile.yml --ref main -f build_signed_ipa=false -f upload_testflight=true`, dann mit `gh run list` bestätigen, dass der Lauf existiert. Die Environments `ios-beta` und `production` brauchen keine Freigabe, nur `main`.
- Erhöht der Merge `nativeSyncProtocolVersion` (`apps/mobile/lib/data/repositories/sync/sync_protocol.dart`), zuerst `gh workflow run deploy.yml --ref main -f ref=<merge-sha>` und mit `gh run watch <id> --exit-status` im Vordergrund auf Erfolg warten, erst dann TestFlight. Sonst lehnt der alte Server die neue App mit `upgrade_required` ab. Endet die Sitzung vorher, den Deploy-Lauf als Wiederaufnahmepunkt übergeben.
- TestFlight braucht nach dem Upload 10–30 Minuten bis zum Gerät; das ist kein Fehler.
