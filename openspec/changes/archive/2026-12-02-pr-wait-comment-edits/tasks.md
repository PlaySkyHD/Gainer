## 1. Helfer
- [x] 1.1 Offline-Tests für bearbeitete Kommentare, Spinner-Platzhalter und den genannten `--since`-Wert ergänzen; vor dem Fix rot.
- [x] 1.2 `pr_wait.py` vergleicht `updated_at`, wertet Spinner-Platzhalter als ausstehend und nennt den `--since`-Wert.

## 2. Anleitung
- [x] 2.1 watch-pull-request und `docs/agent-lessons-learned.md` beschreiben Platzhalter und erneute Prüfung mit `--since`.

## 3. Validierung
- [x] 3.1 Skill-Tests, `check_skill_layers.py` und `openspec validate --specs --strict` grün; Change im selben PR archivieren.
