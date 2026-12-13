# Gemeinsamer Batch-Vertrag

Gilt für deliver-issues und deliver-retro-issues. Dies ist eine Referenz, kein Skill-Aufruf.

Eingabe: Repository, explizite Issue-Liste oder Filter mit endlichem Snapshot, optional Obergrenze und `--mode hybrid|agentic`. Standard ist hybrid. Auswahl und Modus vor Start festhalten, neue Issues nie automatisch aufnehmen. Ein Issue bedeutet einen vollständigen deliver-issue-Lauf mit eigener Retro.

Beide Modi verlangen vor Delivery ein veröffentlichtes vollständiges Refinement einschließlich [Designphase und Readiness-Nachweis](refinement-readiness.md). Nicht bereite Issues mit konkreten Lücken als blocked-needs-refinement ausweisen; der Batch holt ihr initiales Refinement nicht nach. Reine technische Routineentscheidungen gehören zum Agent-Auftrag.

- **hybrid:** Zu Beginn bereits vollständig refinede Issues validieren. Neue wesentliche Fragen dürfen später aufkommen und werden dem Nutzer gestellt. Abhängige Umsetzung wartet auf die Antwort, unabhängige Untersuchung/Issues können weiterlaufen.
- **agentic:** Der Nutzer übergibt bereits vollständig refinede Issues ohne offene Fragen. Read/Refine validieren diese Voraussetzung; sie erteilen keine Erlaubnis, fehlende Produktentscheidungen zu erfinden. Neue materielle Fragen, Zielkonflikte oder fehlende Befugnisse führen zu `blocked-needs-refinement` mit konkreter Frage/Evidenz und Wiederaufnahmepunkt, ohne interaktive Antwortschleife. Keine stillen Annahmen über Produktverhalten. Unabhängige Issues können weiterlaufen.

Skillbasis vor dem Preflight: Vor Read/Refinement Git-Wurzel und HEAD der tatsächlich geladenen Skillquelle feststellen (`git rev-parse --show-toplevel`, `git rev-parse HEAD`), `git fetch origin refs/heads/main:refs/remotes/origin/main` ohne Force ausführen und mit `git rev-list --count HEAD..origin/main` vergleichen. Fehlt nichts, ist kein Merge nötig. Ein sauberer `main`-Checkout (`git status --porcelain` leer), dessen HEAD Vorfahr von origin/main ist und für den keine fremde laufende Arbeit vorliegt, darf mit `git merge --ff-only origin/main` vorgespult werden. Bei uncommitteten Änderungen, fremder aktiver Arbeit, einem Feature-Branch mit fehlenden main-Commits, Divergenz oder Fetchfehler den Batch vor dem Preflight mit Wurzel, Branch, HEAD, origin/main und Grund blockieren; nichts erzwingen, keinen Feature-Branch implizit mergen und keinen anderen Hauptcheckout aus einem Worktree heraus aktualisieren. Nach jedem Fast-forward im Lauf die betroffenen Skills und Instructions aus dem neuen Stand erneut laden und vor Graph-Navigation `graphify update .` ausführen, weil SessionStart im laufenden Turn nicht erneut läuft. Scheitert der Graph-Refresh, das sichtbar melden und Quellen direkt lesen; einen alten Graphen nicht als aktuell bezeichnen. Den Hinweis des SessionStart-Helfers `stale_checkout_notice.py` (siehe `.agents/hooks/README.md`) als Anlass für diese Prüfung nehmen, nicht als Ersatz.

Prüfe für die eingefrorene Auswahl zuerst Read/Refinement. Nicht bereite Issues mit Grund ausweisen, nur bereite liefern; nach vorherigen Merges im einzelnen Delivery-Lauf erneut gegen den aktuellen Stand prüfen. Den Modus unverändert an jeden untergeordneten Skill und delegierten Auftrag weitergeben und im Laufdatensatz speichern. Ein Moduswechsel benötigt eine Nutzeranweisung.

Zwischenstand je Issue: Vor dem Preflight beziehungsweise vor dem Start einer Session pro Issue die im Issue genannten Repository-Pfade mit `git log --oneline --first-parent --since=<createdAt aus read_issue.py> origin/main -- <pfade>` prüfen; `--first-parent` zeigt auch Merge-Commits von PRs, deren eigene Commits älter als das Issue sind. Dazu gehören die zu ändernden Dateien und Dateien, die das Issue nur als Prüfort nennt, etwa Workflow-Dateien. Hauptspecs unter `openspec/specs/` weglassen, weil Archiv-Commits sie oft ändern; `updatedAt` taugt nicht, weil jedes Refinement es verschiebt. Treffer mit Commit und PR in den Preflight und in den Brief der Session übernehmen, als Hinweis auf ein mögliches `already-done`. Nicht automatisch schließen oder überspringen; das entscheidet refine-issue anhand des Inhalts. Das gilt auch für Orchestratoren, die je Issue eine Refinement-Session starten. Beispiel: #814 und `865ecfcf` (#938).

Batch-Reservierung: Vor jeder Auswahl unter `<git-common-dir>/agent-delivery/claims/` (absolut über `git rev-parse --path-format=absolute --git-common-dir`, Ordner bei Bedarf mit `mkdir -p` anlegen) alle `batch-*.json` und `<issue>.lock` lesen. Issues aus Dateien mit fremder `run_id`, aus unlesbaren Dateien und aus Sperren, die nicht nachweislich zu diesem Lauf gehören, gelten als belegt und werden mit Hinweis auf den Pfad ausgelassen. Nach dem Einfrieren die bereiten Issues in der eigenen Datei `claims/batch-<lauf-id>.json` festhalten: `run_id`, `mode`, Worktree oder Thread, Startzeit (UTC, ISO 8601), `issues` als Liste der Nummern und bei Session pro Issue `sessions` (Issue-Nummer zu Session-ID). Zuerst `.tmp-batch-<lauf-id>` schreiben, dann mit `ln` erstmalig veröffentlichen (scheitert bei vorhandenem Ziel) und die Temp-Datei löschen; eine vorhandene Datei derselben Lauf-ID nur bei belegter Wiederaufnahme weiterverwenden. Spätere Änderungen der eigenen Datei (Streichen bei Überschneidung, weitere Auswahl) nur über eine neue `.tmp-batch-<lauf-id>` und atomares `mv` auf die eigene Datei; fremde Dateien nie verändern. Danach alle `batch-*.json` erneut lesen: Bei Überschneidung behält der Lauf mit früherer Startzeit (bei Gleichstand kleinerer Lauf-ID) das Issue, der andere streicht es aus seiner Datei und lässt es aus. Dieselbe Lauf-ID an jeden deliver-issue-Lauf und delegierten Auftrag weitergeben, damit claim-issue die eigene Reservierung erkennt. Beim Abschluss des Batches nach der letzten Retro oder beim endgültigen Abbruch ausschließlich die eigene Datei entfernen. Fremde, scheinbar verwaiste Dateien nie löschen: hybrid legt sie dem Nutzer vor, agentic lässt die Issues mit Pfad als belegt aus.

Standardmäßig seriell liefern; Parallelisierung nur bei entsprechendem Auftrag, eigener Worktree-Isolation und getrennten Dateibereichen. Die Hauptspec der Ziel-Capability (`openspec/specs/<capability>/spec.md`) ist ein gemeinsamer Dateibereich: `openspec archive` hängt neue Anforderungen dort am Ende an, parallele Issues derselben Capability geraten daher beim Merge in Konflikt. Solche Issues seriell mergen oder im Auftrag einplanen, dass jeder spätere PR main integriert, beide Anforderungen erhält und CI, Sonar und Review am neuen Head neu belegt. Abhängigkeiten topologisch einordnen; Blockaden nicht durch blinde Retries umgehen. Merge und Retro getrennt nachhalten, damit nach einem Merge nur die fehlende Retro nachgeholt wird.

Nach jedem abgeschlossenen fachlichen Schritt gilt zusätzlich [der Abschlussvertrag](domain-completion.md). L5-Batches führen insbesondere nach eigenständigem Preflight-Refinement die L3-Retro aus und übergeben dessen Abschluss-ID an deliver-issue. Bereits vom L4-Lauf erledigte Retros nicht wiederholen. Technische Statusabfragen und interne Wiederholungen eines noch offenen fachlichen Schritts erzeugen keine weitere Retro.

## Heartbeat und Stillstand

Dieser Abschnitt gilt für Batches und eigenständig laufende `deliver-issue`-Sessions. Der übrige Batch-Vertrag wird dadurch nicht auf Einzel-Delivery ausgedehnt.

Bietet die Laufzeit einen persistenten Scheduler außerhalb des Agent-Prozesses (in T3, falls verfügbar, `schedule_task` mit `schedule: {"type":"interval","everyMs":1800000}` und `bindToCurrentThread:true`), richtet der verantwortliche Thread einen an ihn gebundenen Heartbeat alle 30 Minuten ein:

- Bei Batches bleibt der Orchestrator zuständig und richtet ihn zu Batchbeginn ein.
- Bei eigenständiger Einzel-Delivery übernimmt die Delivery-Session diese Rolle, sobald der Nutzer im laufenden Auftrag Abwesenheit ankündigt, ohne weitere Erinnerung. Das gilt auch bei aktivem PR-Watch; dieser verhindert keinen noch fehlenden Heartbeat.
- Wird die Issue-Session bereits durch einen Batch überwacht, bleibt dessen Orchestrator Eigentümer. Die Kind-Session richtet keinen zweiten Heartbeat ein.

Vor Einrichtung oder Wiederaufnahme den eigenen Laufdatensatz und vorhandene Scheduler-Aufgaben abgleichen. Einen vorhandenen eigenen Heartbeat wiederverwenden oder aktualisieren, Scheduler-ID und Zuständigkeit im eigenen Laufdatensatz erhalten; keine fremden Aufgaben übernehmen. Nach Einrichtung Intervall und nächsten Termin berichten. Ohne persistenten Scheduler entfällt der Heartbeat mit gemeldeter Einschränkung; keinen eigenen Poll- oder Sleep-Prozess bauen.

Der Prompt nennt Issue beziehungsweise Batch-Auswahl, Lauf-ID, zuständige Session-ID und den absoluten Laufdatensatz, nicht den Chat. Das Git-Common-Dir zur Laufzeit über `git rev-parse --path-format=absolute --git-common-dir` auflösen:

- Einzel-Delivery: `<git-common-dir>/agent-delivery/<issue>.json`.
- Batch: die eigene `<git-common-dir>/agent-delivery/claims/batch-<lauf-id>.json` mit den Session-IDs.

Stille misst der Heartbeat ausschließlich an der letzten Aktivität, die die Laufzeit für die Session meldet; Chat-Schweigen oder Dateizeitstempel belegen keine Inaktivität. Abwesenheit ist kein neuer Auftrag und hebt weder eine ausdrücklich verlangte Pause noch offene Nutzerfragen auf. Je Heartbeat:

- Lauf aktiv oder wartet auf einen PR-Watch: nur neue PRs verknüpfen.
- Eine Session endete ohne Watch, Abschlussbericht, offene Nutzerfrage, ausdrückliche Pause oder Refinement-Blocker und ist laut Laufzeit länger als 20 Minuten still: mit dem Stand aus dem Laufdatensatz im bestehenden Worktree und PR anstoßen, ohne zweiten PR oder Worktree. Wartet sie auf eine Nutzerantwort, ist pausiert oder meldet `blocked-needs-refinement`, nur den Wartezustand melden, nicht anstoßen.
- Batch-Schritt fertig oder endgültig blockiert: Nutzungsgrenze prüfen, sofern ein Pacer konfiguriert ist, dann den nächsten autorisierten Schritt der eingefrorenen Auswahl nach dem bestehenden Batch-Vertrag starten.
- Einzel-Delivery fertig: nur einen ausdrücklich beauftragten Folgeschritt unter den folgenden Übergaberegeln übergeben. Endgültig blockierte Delivery startet keinen automatischen Folgeschritt.

Der Heartbeat ersetzt keine PR-Watches; diese bleiben für CI- und Review-Ereignisse zuständig. Pfade und Grenzwerte eines Pacers gehören in die eigene Umgebung, nicht ins Repo.

### Ausdrücklich beauftragter Folgeschritt

Nur einen tatsächlich erteilten Auftrag übernehmen, beispielsweise Release-Vorbereitung in eigener Session nach abgeschlossener Delivery. Auftrag, Auftragsdatum in UTC, Startbedingung und gewünschte Sessionform sowohl im Laufdatensatz als auch im Heartbeat-Prompt festhalten. Keine neue Arbeit allein aus Abwesenheit ableiten. Die Startbedingung „nach Merge“ ist erst nach bestätigtem Merge, erfüllter Delivery einschließlich Retro und ohne fachlichen Blocker erfüllt; ein konkreter engerer Nutzerauftrag bleibt maßgeblich. Vor dem nächsten Schritt die Nutzungsgrenze prüfen, sofern ein Pacer konfiguriert ist.

Pro Folgeschritt einen stabilen Schlüssel im eigenen Laufdatensatz verwenden und den Status `pending` → `starting` → `started` samt zurückgegebener Session-ID dauerhaft festhalten. Vor dem Launch `starting` speichern. Bei späteren Ticks `starting` und `started` gegen die Laufzeit abgleichen und eine vorhandene Session übernehmen. Einen unklaren Launch-Ausgang klären oder als Blocker melden, niemals blind erneut starten. Beispielsweise besitzt T3 `t3_thread_launch` keinen Retry-Schlüssel; der gespeicherte Übergabestatus ist keine Exactly-once-Garantie des Tools.

Nach bestätigter Übergabe ist der Folgeschritt für den ursprünglichen Delivery-Heartbeat erledigt; die neue Session bearbeitet den übergebenen Auftrag. Ein Threadstart allein führt keinen Release-Dispatch aus. Bei Release-Vorbereitung bleiben Draft und Dispatch von der ausdrücklichen Zustimmung zu konkreter Version, SHA und Notes gemäß dem Zielskill abhängig.

### Aufräumen

Nach Endbericht ohne offenen Folgeschritt beziehungsweise nach bestätigter Übergabe den eigenen Heartbeat löschen; auch nach endgültigem Abbruch mit gemeldetem Blocker. Ein reiner Delivery-Endbericht überspringt keinen noch ausstehenden ausdrücklich beauftragten Folgeschritt. Nur die eigene Scheduler-Aufgabe löschen. Spätere Ticks dürfen weder eine zweite Übergabe noch neue PRs oder Worktrees erzeugen.

## Folgerunden

Während eines Batches entstehende Issues bleiben außerhalb der Auswahl. Bittet der Nutzer darum, startet der Orchestrator nach dem Endbericht eine neue Runde mit frisch eingefrorener Auswahl und eigener Lauf-ID.
