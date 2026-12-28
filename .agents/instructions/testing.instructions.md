---
description: 'Welche Tests Gainer schreibt, welche nicht, und das CI-Zeitbudget.'
applyTo: 'tests/**,apps/mobile/test/**,apps/mobile/integration_test/**,apps/mobile/ios/RunnerTests/**,tools/**/test/**,.github/workflows/**'
paths:
  - "tests/**"
  - "apps/mobile/test/**"
  - "apps/mobile/integration_test/**"
  - "apps/mobile/ios/RunnerTests/**"
  - "tools/**/test/**"
  - ".github/workflows/**"
---

# Tests

Ein Test schützt Verhalten, das ein Nutzer, ein anderer Teil des Systems oder ein Vertrag bemerkt, und schlägt nur fehl, wenn dieses Verhalten bricht. Was der Compiler, ein Analyzer, eine Lint- oder Architekturprüfung erzwingen kann, wird dort erzwungen und bekommt keinen Test. Eine Regel, die sich mechanisch prüfen lässt, gehört in eine Prüfung, nicht als Satz in eine Instruction.

## Kein Test für

- Texte, Übersetzungen, Farben, Abstände, Icons oder die Reihenfolge von Widgets ohne eigenes Verhalten. Ein Finder auf einen Text ist erlaubt, um etwas zu finden, nicht als Prüfung, dass der Text so lautet.
- Inhalte von Markdown, Skills, Instructions, Specs oder Workflows (Wortlaut, Überschriften, Sätze). Struktur, die ein Programm liest (Frontmatter, Schichten, Pfade), prüft ein Validator.
- Getter, Konstruktoren, Records, `copyWith`, `==`/`hashCode`, `toString` und Serialisierung ohne eigene Logik. Verträge zwischen App und Server prüfen die Fixtures unter `contracts/fixtures/` und die OpenAPI-Prüfung.
- Verhalten von Frameworks und Paketen (EF Core, ASP.NET, Flutter, Drift, Provider).
- Spiegel von Mocks: ein Test, der nur nachweist, dass der Code die Methode aufruft, die er aufruft.
- Mehrere Fälle derselben Äquivalenzklasse. Je Klasse ein Fall, dazu die Grenzen (knapp darunter, genau darauf, knapp darüber). Viele Eingaben einer Rechen- oder Merge-Regel deckt ein Property-Test ab, keine lange Tabelle.
- Dasselbe Verhalten auf mehreren Ebenen. Es bleibt der Test auf der Ebene, auf der der Fehler auffällt: Backend-Verhalten im Integrationstest gegen Postgres, App-Logik im Test von Repository oder ViewModel, Widget-Tests nur für Interaktion (Zustandswechsel, Navigation, Fehler- und Leerpfade).
- Ein Golden je Zustand, der anders aussieht. Keine Goldens für Varianten, die nur Text, Zahlen oder Textgröße ändern; Überlauf bei großer Schrift prüft ein Widget-Test ohne Bild.

## Bevorzugt

- Integrationstests gegen Postgres für Backend, Sync und Nutzerisolation.
- Gemeinsame Fixtures für Kennzahlen, die App und Server beide rechnen (differenzieller Test).
- Property-Tests für Rechnungen, Rundung, Merge und Sync-Zusammenfassung (CsCheck im Backend, feste Seeds in Dart).
- Nimmt ein neues oder geändertes Formular offene Eingaben mit, wenn ein Wechsel von Tag oder Auswahl einen anderen gespeicherten Stand lädt, liegt sein Zustand in einer reinen Klasse. Ein Test spielt alle kurzen Folgen aus Eingabe, Leeren und Wechsel und vergleicht nach jedem Schritt, was Sichern schreiben oder löschen würde, mit einem unabhängigen Soll. Vorbild: `body_measurements_draft_test.dart` mit `measurements_draft_oracle.dart`.
- Ein Test aller kurzen Schrittfolgen gegen ein unabhängiges Soll speist den Code über dieselbe Zusammenfassung wie die App, nicht über nachgebaute Eingaben. Sichert eine Quelle keine Reihenfolge zu, läuft er in beiden Reihenfolgen. Vor dem Push jede Regel einzeln in einer Kopie außerhalb des Worktrees entfernen: Mindestens ein Test muss rot werden, sonst fehlt ein Schritt oder ein Einzelfall. Vorbild: `waist_import_ledger_test.dart` mit `waist_import_oracle.dart` und `health_waist_sync_test.dart` (#1217).
- Architektur- und Lint-Prüfungen für Konventionen statt Review-Hinweisen (`tests/Gainer.ArchitectureTests`, `tools/dart-complexity/lints.dart`, `scripts/lint.sh`).
- Das Sync-Protokoll beschreibt ein TLA+-Modell (`formal/sync`, `scripts/check_tla.sh`, Job `formal`). Es liest keinen Code: Wer eine der Stellen ändert, die `formal/sync/README.md` nennt, zieht das Modell im selben PR nach.
- Ein Bugfix-Test schlägt ohne den Fix fehl. Kann der Typ, ein Analyzer oder eine Architekturprüfung den Fehler verhindern, ist das der Fix statt eines Tests.

## Laufzeit

- Jeder Job, der für Pull Requests läuft, endet in höchstens 12 Minuten (`timeout-minutes` ≤ 12, `tests/skills/test_ci_budget.py`). Wird ein Job zu langsam, zuerst Tests mit wenig Wert löschen, dann sharden.
- Der iOS-Simulator läuft nur, wenn sich nativer Code ändert (`apps/mobile/ios/**`, Pigeon, Plugins). XCTests prüfen nur, was ohne iOS-Laufzeit nicht prüfbar ist (HealthKit, Watch, Standort, Live Activities); reine Logik gehört in Dart.
- Die Mutationstests (`mutation.yml`, wöchentlich) zeigen Tests, die keinen Fehler fangen. Solche Tests werden gelöscht oder geschärft, nicht ergänzt.
