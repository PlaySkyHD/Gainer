# Tasks

## 1. Repository-Prüfung

- [x] 1.1 `tests/skills/test_release_safety.py` mit den Fällen ignorierte Datei, Verstoß bei Abhängigkeit und Medium, gelöschte Datei, fehlgeschlagenes Git und `-ArtifactPaths`. Prüfung: `python3 -m unittest tests/skills/test_release_safety.py`, vor 1.2 rot bei „ignoriert“ und „ohne Git-Repository“.
- [x] 1.2 `Get-RepositoryFiles` in `scripts/Test-ReleaseSafety.ps1` ersetzt beide rekursiven Dateilisten. Prüfung: Tests aus 1.1 grün und `pwsh ./scripts/Test-ReleaseSafety.ps1 -CheckRepositoryPolicy` grün mit vorhandenem `graphify-out/graph.json`; CI-Job `lint`.
- [x] 1.3 Dateinamen mit Wagenrücklauf, Backslash oder führendem U+FEFF prüfen und bei ungültigem UTF-8 scheitern. Prüfung: `test_unusual_file_names_are_checked` und `test_undecodable_file_name_fails_the_check`, vorher rot.
- [x] 1.4 Gelöschte Dateien bytegenau vor der Dekodierung ausschließen. Prüfung: `test_deleted_files_are_told_apart_by_their_exact_name`, vorher rot.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh` und `openspec validate limit-policy-check-to-repository-files --strict` grün.
