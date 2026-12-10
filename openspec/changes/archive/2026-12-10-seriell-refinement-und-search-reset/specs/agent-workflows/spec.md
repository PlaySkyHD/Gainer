## ADDED Requirements

### Requirement: Mehrere Ideen und Refinements nacheinander
`run-with-retro` und `refinement` SHALL mehrere Ideen oder Issues eines Auftrags, auch eine Folge-Issue-Queue, nacheinander bearbeiten; parallele Unteragenten oder Sessions dafür nur auf ausdrücklichen Nutzerauftrag. Ein Unteragent SHALL höchstens ein Refinement übernehmen und Folge-Issues als Queue zurückgeben. Bei einem Paket oder bei Folge-Issues SHALL der Auftraggeber die Paketprüfung ausführen, bevor ein Issue des Pakets `ready` oder Todo erhält.

#### Scenario: Mehrere Ideen ohne Parallelauftrag
- **GIVEN** ein Nutzer beauftragt `create-idea` über `run-with-retro` für sieben Ideen, ohne Parallelität zu verlangen
- **WHEN** der Agent die Ideen bearbeitet
- **THEN** legt er sie nacheinander an und startet keine parallelen Unteragenten oder Forks.

#### Scenario: Ausdrücklicher Parallelauftrag
- **GIVEN** der Nutzer verlangt ausdrücklich parallele Sessions je Issue
- **WHEN** der Agent den Auftrag plant
- **THEN** darf er die Arbeit auf parallele Sessions verteilen.

#### Scenario: Unteragent mit Folge-Issues
- **GIVEN** der Auftraggeber delegiert das Refinement eines Issues an einen Unteragenten, ohne ein Paket zu nennen, und dabei entstehen Folge-Issues
- **WHEN** der Unteragent sein Refinement abschließt
- **THEN** gibt er die Folge-Issues als Queue zurück, ohne sie selbst zu refinen, meldet seine Bereitschaft nur vorläufig und setzt kein Todo; der Auftraggeber vergibt für jedes Folge-Issue einen eigenen Auftrag und bestätigt `ready` und Todo des Pakets erst nach der Paketprüfung.

### Requirement: Wiederaufnahmepunkt bei erschöpftem Search-Kontingent
`search-issue` SHALL einen Rate-Limit-Fehler der Suche als solchen ausweisen und als Wiederaufnahmepunkt den Reset-Zeitpunkt aus `gh api rate_limit --jq .resources.search.reset` nennen. Der Aufrufer SHALL bis dahin warten, die Suche einmal wiederholen, bei erneutem Fehler einen Blocker mit Reset-Zeitpunkt melden und SHALL NOT aus dem Fehler ein leeres Ergebnis ableiten.

#### Scenario: Suche scheitert mit HTTP 403
- **GIVEN** `search_issue.py` endet mit HTTP 403, weil das Search-Kontingent von 30 Anfragen pro Minute erschöpft ist
- **WHEN** der Agent das Ergebnis auswertet
- **THEN** meldet er einen Rate-Limit-Fehler mit dem Reset-Zeitpunkt, wartet bis dahin und wiederholt die Suche einmal, statt „keine Treffer“ zu melden.

#### Scenario: Wiederholung scheitert erneut
- **GIVEN** die Suche scheitert nach dem Warten bis zum Reset-Zeitpunkt erneut mit einem Rate-Limit-Fehler
- **WHEN** der Aufrufer das Ergebnis auswertet
- **THEN** meldet er den Fehler mit Reset-Zeitpunkt als Blocker und startet keine weitere Wiederholung.
