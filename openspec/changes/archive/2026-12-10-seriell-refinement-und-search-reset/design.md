## Context

Siehe proposal.md, Abschnitt Why. Eine Seriell-Regel gibt es bisher nur für Delivery (`batch-delivery.md`, `deliver-issues`), für Animationsaudits (`improve-animations`) und für die Graph-Extraktion (`graphify`). Alle verlangen für Parallelität einen ausdrücklichen Auftrag. `search_issue.py` reicht einen 403 über `scripts/github_api.py` als `GitHub API GET search/issues failed: …` weiter, ohne Reset-Zeit.

## Goals / Non-Goals

Goals: Ideen- und Refinement-Aufträge folgen derselben Seriell-Regel wie Delivery, und ein Rate-Limit-Fehler der Suche hat einen ermittelbaren Wiederaufnahmepunkt.

Non-Goals: kein Ausgeben der Reset-Zeit im Skript. Das Kontingent ist pro Konto global, und der Befehl liefert den Wert auch für Fehler aus anderen Werkzeugen.

## Decisions

- **Regel im Einstieg, Kurzfassung in `refinement`.** Die vollständige Regel steht in `run-with-retro` Schritt 2, weil dort der Top-Level-Agent über Unteragenten entscheidet. `refinement` (L3) nennt nur die serielle Queue und verweist auf `batch-delivery.md`. Ein Link auf die SKILL.md des L5-Einstiegs wäre ein Aufruf nach oben und verstieße gegen die Schichtregel.
- **Ein Refinement je Unteragent, ohne Einschränkung auf Features mit Entwurf.** Kommentar 3 zu #822 schlug die Grenze für „ein Refinement eines Features mit Entwurf“ vor. Die Kontextkosten eines Forks hängen nicht vom Entwurf ab, deshalb gilt die Grenze für jedes Refinement.
- **Paketprüfung beim Auftraggeber.** Verteilt der Auftraggeber ein Paket auf Unteragenten oder vergibt er Folge-Issues als eigene Aufträge, sieht nur er alle Issues. Er führt die Paketprüfung aus `refinement-readiness.md` aus, bevor `ready` und Todo bestätigt werden. Nennt der Auftrag ein Paket oder entstehen Folge-Issues, meldet der Unteragent seine Bereitschaft deshalb nur vorläufig und setzt kein Todo. `refinement` trägt die Gegenseite neben seiner Vorrangregel für einen auf das Hauptissue beschränkten Auftrag, und Schritt 8 entfällt nur bei einem Issue ohne Folge-Issues. Ein Paket, das erst im Unteragenten entsteht, kann der vorher geschriebene Auftrag nicht nennen; deshalb reicht die Nennung im Auftrag allein nicht. Verworfen: die Prüfung dem letzten Unteragenten überlassen; dessen Auftrag umfasst nur ein Issue.
- **Parallelregel nur für die Ideen und Issues des Auftrags.** Andere Ziele von `run-with-retro` behalten ihre eigene Parallelität, etwa das parallele Zweit-Review in `code-review`.
- **Einmal wiederholen statt Schleife.** Das Search-Kontingent wird jede Minute zurückgesetzt. Eine Wiederholung nach dem Reset genügt; scheitert sie erneut, meldet der Aufrufer den Fehler als Blocker.

## Risks / Trade-offs

- [Serielle Abarbeitung dauert länger] → Der Nutzer kann Parallelität ausdrücklich beauftragen; dann gelten die Grenzen je Unteragent weiter.
- [Ein sekundäres Rate-Limit von GitHub hat keinen Reset in `rate_limit`] → Die einmalige Wiederholung bleibt begrenzt; ein erneuter Fehler wird gemeldet, nicht wiederholt.
