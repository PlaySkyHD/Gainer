## Why

Im Refinement von #817 (Lauf `rwr-20261209-training-feedback`) sah der erste Entwurf für „Gespeicherte Lebensmittel“ Löschen per Wischen ohne Rückfrage vor, gestützt auf den apple-design-Grundsatz „a confirmation dialog only for genuinely destructive, irreversible actions“. Gainers Spec `app-design` verlangt in „Listenzeilen und Gesten“ dagegen Löschen nach Bestätigung. Das fiel erst beim späten Spec-Abgleich auf, weil kein Skill unter `.agents/` die Spec nennt; apple-design spricht nur allgemein von Vorrang der „Gainer-/Cupertino-Komponenten“ (#830).

## What Changes

- `.agents/skills/apple-design/SKILL.md`, Einleitung: Nach dem Vorrang-Satz steht, dass Gainers Konventionen für die iPhone-App verbindlich in `openspec/specs/app-design/spec.md` stehen. Vor Designentscheidungen für die iPhone-App listet der Agent ihre Anforderungen auf und liest die betroffenen samt Szenarien. Widerspricht ein Grundsatz des Skills oder eine native Plattformkonvention der Spec, gilt die Spec; eine Abweichung ist eine Produktentscheidung samt Spec-Delta. Beispiel ist der Widerspruch aus #817.
- `.agents/skills/refine-issue/SKILL.md` (Absatz zu apple-design) und `.agents/skills/specialist-routing.md` (Absatz zu apple-design): Der Hinweis auf Gainer-Konventionen nennt die Spec `app-design` und verweist auf die Regel in apple-design.
- Neuer Test `tests/skills/test_apple_design_app_spec.py` für die drei Stellen.

Non-Goals: keine Änderung an der Spec `app-design` selbst und an den übrigen Abschnitten von apple-design. Kein Verweis auf die Uhr-Vorlage in apple-design; sie bleibt über `refinement-readiness.md` eingebunden (#848). Keine Änderung an `refinement-readiness.md` und keine automatische Prüfung, ob ein Entwurf der Spec folgt. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: apple-design nennt die Spec `app-design` als verbindliche Quelle der Gainer-Konventionen für die iPhone-App und lässt sie bei Widerspruch vor den eigenen Grundsätzen und nativen Plattformkonventionen gelten; refine-issue und `specialist-routing.md` verweisen darauf.

## Impact

Ein Absatz in `apple-design/SKILL.md`, je ein Klammerzusatz in `refine-issue/SKILL.md` und `specialist-routing.md` und ein neuer Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht.
