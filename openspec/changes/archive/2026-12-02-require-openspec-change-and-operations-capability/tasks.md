## 1. Capability operations

- [x] 1.1 Delta `specs/operations/spec.md` mit den fünf Anforderungen gegen `backup.sh`, `restore.sh`, `deploy/systemd/gainer-backup.*`, `backup-drill.yml`, `Test-BackupRestoreDrill.sh`, `src/Gainer.AppHost/Program.cs` und `deploy/RUNBOOK.md` abgleichen. Prüfende Tests: Restore-Drill (Exit 64, Retention, Restore-Guards) mit `systemd-analyze verify` im Workflow `backup-drill.yml` sowie `AppHostTopologyTests`.
- [x] 1.2 `deploy/RUNBOOK.md` „Local restore drill“ nennt die Migrationen als Auslöser wie der Workflow. Prüfung: Abgleich mit `backup-drill.yml`.

## 2. Regeln

- [x] 2.1 `code-review.instructions.md` Abschnitt „OpenSpec“: Change ausnahmslos, `operations`/`agent-workflows`, fehlender Change ist Befund „Wichtig“. Prüfung: Review-Abgleich mit dem Akzeptanzkriterium.
- [x] 2.2 `implement-issue` Schritt 1, `refine-issue` und `refinement-readiness.md` verweisen auf die Regel; „Kein OpenSpec-Change“ ergibt `blocked-needs-refinement`. Prüfung: `grep -rn -i "kein openspec-change" .agents` findet nur das Verbot.
- [x] 2.3 `.github/pull_request_template.md`: „(falls zutreffend)“ an der Change-Checkbox streichen. Prüfung: grep.

## 3. Validierung

- [x] 3.1 `openspec validate --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; Change im selben PR archivieren, Purpose der neuen Spec `operations` setzen und `openspec validate --specs --strict` grün.
