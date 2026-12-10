## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` f2c005d1 am 2026-12-10:

- `git grep -n "app-design" origin/main -- .agents` findet keinen Treffer; nur der Skillname `apple-design` kommt vor.
- `apple-design/SKILL.md` Z. 14: „Bestehende Gainer-/Cupertino-Komponenten und native Plattformkonventionen haben Vorrang.“ Z. 252 (Abschnitt 16, Grundsatz „Agency“): „a confirmation dialog only for genuinely destructive, irreversible actions“.
- `refine-issue/SKILL.md` Z. 30 („… und Gainer-Konventionen anwenden“) und `specialist-routing.md` Z. 13 („Gainer-/Flutter-/Cupertino-Konventionen gelten“) nennen keine Quelle.
- `openspec/specs/app-design/spec.md` hat 42 Anforderungen. Ihr Purpose beschränkt sie auf die iPhone-App. „Listenzeilen und Gesten“ (Z. 192) verlangt Löschen per Wischen nach Bestätigung; „Bestätigungsdialoge“ (Z. 150) und „Bestätigung, Fehler und Haptik“ (Z. 272) regeln Dialoge und „Rückgängig“.
- `agent-workflows`, Anforderung „Apple Design im UI-Refinement“: Grundsätze „auf vorhandene Gainer-/Flutter-/Cupertino-Konventionen“ anwenden, ohne Quelle.
- #848 hat `apple-design/references/watch-draft.html` ergänzt; darauf verweist nur `refinement-readiness.md` (Anforderung „Vorlage für Uhr-Entwürfe“).

## Goals / Non-Goals

Goals: Ein Agent, der apple-design lädt, kennt die Spec `app-design` vor seiner ersten Designentscheidung und weiß, welche Quelle bei Widerspruch gilt.

Non-Goals: keine Prüfung per Skript, ob ein Entwurf der Spec folgt; das bleibt Sorgfalt im Refinement und Review.

## Decisions

- **Regel nur in apple-design, Verweise an den anderen Stellen.** So steht es im Issue. apple-design wird in Refinement, Umsetzung und Review geladen; eine Kopie in refine-issue und `specialist-routing.md` würde auseinanderlaufen.
- **Text des Issues mit drei Präzisierungen.** (1) „Gainers Konventionen für die iPhone-App“: Der Purpose der Spec nennt nur die iPhone-App. Ohne Einschränkung läse ein Agent für Watch-Ansichten die Spec als verbindlich, obwohl dort die Uhr-Vorlage aus #848 den Stil festhält. (2) Das Beispiel zitiert den Grundsatz wörtlich aus Abschnitt 16 statt der Umschreibung „Bestätigung nur bei Irreversiblem“, damit ein Agent die Stelle im Skill findet; die Gegenseite nennt die Anforderung beim Namen. (3) „deren Anforderungen“ wird zu „die Anforderungen der Spec“, weil sich „deren“ sonst auf die Konventionen beziehen ließe.
- **Präzisierungen aus Review-Runde 1 (Claude, Head a54756fb).** (4) Die Konfliktregel nennt neben den Grundsätzen auch native Plattformkonventionen: Der unveränderte Satz davor gibt ihnen Vorrang, und das native iOS-Wischen löscht ohne Rückfrage; ohne Zusatz käme der Fehler aus #817 auf diesem Weg zurück. Eine verbindliche Spec, deren Abweichung eine Produktentscheidung ist, gilt nach dem Issue gegenüber jeder anderen Quelle; die Rangfolge ist damit Spec, dann Komponenten und native Konventionen, dann die Grundsätze. (5) Der Befehl listet nur die Überschriften auf; der Satz verlangt deshalb wie `refine-issue` (Spec-Abgleich), die betroffenen Anforderungen samt Szenarien zu lesen. (6) Lesepflicht und Konfliktregel gelten ausdrücklich nur für Designentscheidungen der iPhone-App („für die iPhone-App“, „dabei“), nicht nur der erste Satz.
- **Zwei Anforderungen statt einer.** Die Regel in apple-design und die Verweise in refine-issue und `specialist-routing.md` stehen in getrennten ADDED-Anforderungen, damit jede unter 500 Zeichen bleibt.
- **Kein Verweis auf die Uhr-Vorlage in apple-design.** #848 hat ausdrücklich nur `refinement-readiness.md` geändert. Die neue Einschränkung auf die iPhone-App widerspricht der Vorlage nicht und braucht keinen zweiten Verweis.
- **Klammerzusatz in refine-issue und `specialist-routing.md`.** „(Spec `app-design`, Regel in apple-design)“ wie im Issue. Ein Markdown-Link auf apple-design ist in refine-issue unnötig, weil derselbe Absatz ihn schon enthält, und `specialist-routing.md` nennt Skills im Fließtext ohne Link.
- **ADDED statt MODIFIED.** Nach `implement-issue` Schritt 2 bekommen die neuen Pflichten eigene Anforderungen, statt „Apple Design im UI-Refinement“ zu verlängern.
- **Eigene Testdatei.** Wie bei #840, #846 und #848 hält ein eigener Test Konflikte mit parallelen Issues klein. Er prüft auch, dass die im Skill genannten Anforderungen in der Spec und der zitierte Grundsatz im Skill stehen, damit eine Umbenennung den Verweis nicht unbemerkt veralten lässt.

## Risks / Trade-offs

- [Eine Anforderung der Spec wird umbenannt] → Der Test schlägt fehl und verlangt, das Beispiel in apple-design anzupassen.
- [Der Lesebefehl nutzt `origin/main`; ein Branch, der die Spec ändert, liest den alten Stand] → Für die Designentscheidung im Refinement ist `origin/main` die Zielbasis; der eigene Spec-Delta steht im Change desselben Branches.
