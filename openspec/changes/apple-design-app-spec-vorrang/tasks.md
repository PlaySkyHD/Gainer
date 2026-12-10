## 1. Regel in apple-design

- [x] 1.1 Test `AppleDesignAppSpecTests` in `tests/skills/test_apple_design_app_spec.py`: findet in `.agents/skills/apple-design/SKILL.md` genau einen Absatz, der mit „Im UI-Refinement liefert dieser L1-Skill“ beginnt. Prüft darin den Vorrang-Satz, „Gainers Konventionen für die iPhone-App stehen verbindlich in `openspec/specs/app-design/spec.md`“, den Lesebefehl `git grep -n 'Requirement:' origin/main -- openspec/specs/app-design/spec.md`, „gilt die Spec“ und „Produktentscheidung samt Spec-Delta“. Prüft, dass die Spec existiert, jede im Absatz genannte Anforderung („Listenzeilen und Gesten“, „Bestätigungsdialoge“, „Bestätigung, Fehler und Haptik“) dort als `### Requirement:` steht und der zitierte Grundsatz „a confirmation dialog only for genuinely destructive, irreversible actions“ im Skill vorkommt. Prüfung: Test rot vor 1.2.
- [x] 1.2 `apple-design/SKILL.md` Z. 14: nach dem Vorrang-Satz die Regel nach design.md einfügen. Prüfung: Test aus 1.1 grün; `git grep -n "openspec/specs/app-design/spec.md" -- .agents/skills/apple-design/SKILL.md` findet den Absatz samt Lesebefehl.

## 2. Verweise

- [x] 2.1 Tests `RefineIssueAppSpecTests` und `SpecialistRoutingAppSpecTests` in derselben Datei: Der Absatz in `refine-issue/SKILL.md`, der mit „Bei UI-Aufgaben“ beginnt, enthält „Gainer-Konventionen (Spec `app-design`, Regel in apple-design) anwenden“; der Absatz in `specialist-routing.md`, der mit „Bei fachlich betroffenen UI-Entscheidungen“ beginnt, enthält „Gainer-/Flutter-/Cupertino-Konventionen gelten (Spec `app-design`, Regel in apple-design)“. Prüfung: Tests rot vor 2.2.
- [x] 2.2 `refine-issue/SKILL.md` Z. 30 und `specialist-routing.md` Z. 13: Klammerzusatz einfügen. Prüfung: Tests aus 2.1 grün.

## 3. Validierung

- [x] 3.1 `openspec validate apple-design-app-spec-vorrang --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
