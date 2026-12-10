## 1. Regeln

- [x] 1.1 `search-issue/SKILL.md`, Beispielbefehl: `--query '<Begriff>' --query '<Synonym>'`. Prüfung: `SearchIssueVariantFormTests.test_example_command_uses_single_terms` in `tests/skills/test_search_issue_variants.py`.
- [x] 1.2 `search-issue/SKILL.md`, Absatz nach dem Beispielbefehl: Varianten aus ein bis zwei Begriffen, Synonyme als eigene Varianten, UND-Verknüpfung genannt, `in:title,body` erlaubt, Regel zu Repository, Typ, Zustand und Labels unverändert, keine „Phrasen“ mehr. Prüfung: `SearchIssueVariantFormTests.test_variant_paragraph_names_and_semantics`.
- [x] 1.3 `search-issue/SKILL.md`, Absatz zu `complete=false`: Mehrwort-Variante mit 0 Treffern mit den einzelnen Begriffen wiederholen, nach dem Satz zur Duplikatfreiheit. Prüfung: `SearchIssueVariantFormTests.test_zero_hit_multiword_variant_is_split`.

## 2. Validierung

- [x] 2.1 `openspec validate search-issue-variantenform --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
