# Fachliche Skills im Issue-Workflow auswählen

Routing erfolgt anhand des refineden Auftrags und des tatsächlichen Diffs, nicht allein anhand eines Schlüsselworts oder eines Dateipfads. Es erweitert keinen Scope. Der zuständige höhere Skill ruft nur im Manifest deklarierte tiefere Skills auf.

## Graph-Navigation

Bei Repository-Untersuchung rufen refinement (L3) oder deliver-issue (L4) den graphify-Skill (L2) mit der konkreten Navigationsfrage auf. Nach Anlage des Worktrees den Graphzustand dort prüfen: vorhandenen Graph über query/path/explain nutzen, fehlenden oder nachweislich veralteten Graph über den AST-Update-Weg aktualisieren. Kein vollständiger semantischer Build, Medienimport, Export oder Agent-Fan-out für gewöhnliche Code-Navigation.

Fehlt die Graphify-CLI, die Einschränkung einmal melden und die erlaubte lesende Repository-Navigation verwenden. Keine erfolgreiche Graph-Aktualisierung behaupten. Untere Skills verwenden die in Repository-Instructions vorgegebenen CLI-Navigationsbefehle; sie laden keinen gleichrangigen oder höheren Graphify-Skill. Nach Codeänderungen den Graph per CLI aktualisieren, soweit das Werkzeug verfügbar ist.

## Modell für Unteragenten

Lesende Recherche-Unteragenten setzen ihr Modell ausdrücklich, denn ohne Angabe erben sie das Modell des Hauptagenten.

- Lesende Recherche und Code-Navigation, die nur Fundstellen zusammenträgt (in Claude Code Agent-Typ `Explore` oder ein gleichwertiger rein lesender Auftrag), läuft in Claude Code mit `model: "sonnet"`.
- Unteragenten für Review, Audit oder Umsetzung wählen ihr Modell nach dem jeweiligen Skill, etwa aus dem Live-Katalog in code-review, improve-animations und deliver-issues. Diese Regel ändert daran nichts.
- Codex wählt das Modell über seine eigene Konfiguration; diese Regel betrifft nur Claude Code.

## UI-Refinement mit Apple Design

Bei fachlich betroffenen UI-Entscheidungen ruft refine-issue (L2) apple-design (L1) auf. Auslöser sind etwa Hierarchie, Navigation, Formular-/Sheet-Verhalten, Gesten, Rückmeldung, Typografie und Barrierefreiheit. Gainer-/Flutter-/Cupertino-Konventionen gelten (Spec `app-design`, Regel in apple-design); Erkenntnisse als konkrete Akzeptanzkriterien und geeignete Prüfungen festhalten. Der Aufruf bleibt Planung und startet weder Codeänderungen noch ein allgemeines Redesign. Vorhandene Entscheidungen wiederverwenden.

Statische UI-Aufgaben können diesen Design-Aufruf benötigen, ohne ein Motion-Audit auszulösen. Backend-Änderungen und reine Textkorrekturen ohne Designentscheidung benötigen ihn nicht. Den Aufruf beziehungsweise die begründete Nichtbetroffenheit wie die übrigen Routing-Entscheidungen ausweisen. Die anschließende Retro gehört zum fachlichen Refinement-Abschluss.

## Animationen und Bewegung

- **Refinement:** Betrifft der Auftrag ausdrücklich Animationen, Übergänge, Gestenphysik oder Bewegungs-Barrierefreiheit, nutzt refine-issue (L2) audit-animations (L1) für den betroffenen Bereich. Das Audit klärt das aktuelle Verhalten und prüfbare Motion-Kriterien, implementiert aber nichts. Ein rein statisches UI-Thema löst kein Motion-Audit aus.
- **Umfassendes Audit als Issue-Scope:** Wenn der beauftragte Scope ein Audit mehrerer Komponenten oder priorisierte Animationspläne verlangt, nutzt deliver-issue (L4) improve-animations (L2). Nur den vereinbarten Bereich untersuchen. Ergebnisse vorhandener gezielter Audits übernehmen und nur fehlende Bereiche ergänzen. Neue Vorschläge werden nicht automatisch zu akzeptierten Implementierungs-Tasks.
- **Gewöhnliche Feature-Umsetzung mit Bewegung:** implement-issue (L2) nutzt animate (L1) für die betroffenen OpenSpec-Tasks und review-animations (L1) für deren Motion-Diff. Backend-/Sync-Anteile verbleiben im selben bestehenden Implementierungsablauf. Keine zweite Implementierung parallel starten.
- **Bereits ausgewählter vollständiger Animationsplan:** Deckt ein bestätigter Plan den gesamten Implementierungsumfang ab, wählt deliver-issue (L4) implement-animation-plan (L3) anstelle von implement-issue. Den vorhandenen Worktree, refinementsfähigen Auftrag und gegebenenfalls Change übergeben. Im Delivery-Lauf bleibt der Change bis pr-delivery aktiv; keine zweite Archivierung oder PR-Anlage im Plan-Skill.
- **PR-Abschluss:** pr-delivery (L3) nutzt review-animations (L1), sobald der aktuelle Diff Motion-Verhalten tatsächlich ändert. Das gilt auch für unerwartet später hinzugekommene Bewegung, gemeinsam genutzte Motion-Bausteine und reduzierte Bewegung. Die Prüfung deckt den aktuellen Head ab und wird bei relevanter Nacharbeit erneuert.

Ein vorhandener Widget-Pfad allein reicht nicht als Auslöser. Änderungen an Text, Datenzugriff, statischem Layout oder ausschließlich Dokumentation benötigen keinen Motion-Skill. Ungeklärte Produktentscheidungen folgen hybrid/agentic; sie erlauben keine stillen neuen Animationen.

## Wiederverwendung und Nachweise

Halte im Laufdatensatz die fachliche Routing-Entscheidung mit Beleg fest: verwendete Skills, zugehöriger Scope, wiederverwendete Audit-/Planbelege und Grund für übersprungene Spezialprüfungen. Auch bei einem neuen Head den tatsächlichen Diff prüfen; ein früheres „nicht betroffen“ gilt nicht pauschal weiter.

Diese eingebundenen Spezialaufrufe gehören zum fachlichen Abschluss ihrer Phase. Audit-Vorbereitung und Planumsetzung, die als eigenständige fachliche Schritte abgeschlossen werden, erhalten ihre Retro durch den zuständigen höheren Aufrufer. Keine zusätzliche Retro pro Hilfsaufruf oder internem Review-Durchlauf.
