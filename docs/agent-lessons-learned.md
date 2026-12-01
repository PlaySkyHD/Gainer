# Lessons Learned für Agents

Erkenntnisse aus der Umsetzung von Trainingssystem, App-Design, Health-Check-in, Timer und Sync (Oktober 2026). Jeder Agent, der in diesem Repo arbeitet oder Subagents steuert, liest diese Datei vor dem ersten Schritt.

## 1. Subagents und Worktrees

- **Worktrees starten auf `main`, nicht auf deinem Feature-Branch.** Ein Subagent mit `isolation: worktree` sieht deine neuen Bausteine und OpenSpec-Dateien nicht. Erster Schritt im Subagent-Prompt deshalb `git fetch origin` und danach `git switch -c <branch> origin/main`, erst nachdem alle Vorgänger gemergt sind (siehe „Keine gestapelten PRs“).
- **Shell in isolierten Worktrees.** Die Isolation hat verkettete Git-Startbefehle (`git fetch … && git switch … && graphify update .`) und `git -C ..` (Pfad außerhalb des Worktrees) abgelehnt. Git-Setup deshalb als einzelne Befehle ausführen, kein `git -C` auf Pfade außerhalb. Das Arbeitsverzeichnis wird zwischen Aufrufen zurückgesetzt: App-Prüfungen als ein Aufruf `cd apps/mobile && flutter test …`. Wird ein zusammengesetzter Befehl abgelehnt, ihn in Einzelbefehle mit absoluten Pfaden zerlegen.
- **Graphify-Graph im Worktree zuerst bauen.** `graphify-out/` steht in `.gitignore`, ein neuer Worktree hat also keinen Graphen, und die Regel „erst `graphify query`“ läuft ins Leere. Erster Schritt in jedem Worktree und in jedem Subagent-Prompt: `graphify update .` (nur AST, keine API-Kosten, etwa 35 Sekunden). Danach erst suchen oder Dateien lesen.
- **Gemeinsame Bausteine zuerst, dann parallel.** Wenn mehrere Agents dieselbe Komponente brauchen (z. B. einen neuen Parameter an `GainerGroupedSection`), liefert der Orchestrator sie vorher als eigenen PR nach `main`. Sonst erfindet jeder Agent seine eigene Variante und es entstehen Merge-Konflikte.
- **Keine gestapelten PRs.** `gh stack` gibt es auf diesem Host nicht (gh 2.46.0 ohne Erweiterungen, Stand Dezember 2026); keine Stack-Erweiterung installieren oder voraussetzen. Beim UI-Feedback-Umbau (#384–#392) zeigten vier Bereichs-PRs per `--base` auf einen Basis-Branch, und nach jedem Review-Fix der Basis musste jeder Agent sie von Hand nachmergen. Stattdessen: Basis-PR zuerst mergen, abhängige Issues danach von frischem `origin/main` starten. Unabhängige Bereiche laufen als Geschwister-PRs direkt gegen `main`. Ablauf: Skill deliver-issues.
- **Ein Agent pro Dateibereich.** Zwei Agents, die gleichzeitig `sync_repository.dart` oder dieselbe große Screen-Datei ändern, blockieren sich. Abhängige Arbeit nacheinander erledigen: Branch B beginnt erst nach dem Merge von A auf `origin/main`.
- **„Fertig“ ist nicht geprüft.** Jedes Agent-Ergebnis vor dem PR selbst prüfen: `flutter analyze`, `flutter test` für die betroffenen Ordner, Format-Check und eine lesbare Vorschau (siehe 3). Beim Review gefunden: falsch platzierte Einheiten in Formularzeilen, Überlauf bei Textgröße 2, eine falsch gerechnete Zahl in einer Spec.
- **Modellwahl:** Modell und Parallelitätsgrenzen über den Live-Katalog der aktiven Runtime wählen. Kleine abgegrenzte Aufgaben brauchen weniger Kontext als Sync, nativer Code oder Session-Sicherheit. Batch-Regeln stehen im Skill deliver-issues; keine festen Providernamen in allgemeinen Briefs.
- **API-Limit (`rate_limit`):** Bricht ein Subagent ab, nach der genannten Reset-Zeit per `SendMessage` an dieselbe Agent-ID fortsetzen, keinen neuen Agent starten. Worktree und Transkript bleiben erhalten. Vorher als Orchestrator `git -C <worktree> status` ausführen (das `git -C`-Verbot oben gilt für Agents im Worktree), denn ein Merge kann offen und Änderungen können uncommittet sein. Beides im Fortsetzungsauftrag nennen.
- **Lange Suiten nicht abwarten.** `flutter test` gesamt braucht auf dem Host 13–19 Minuten und läuft im Vordergrund ins 10-Minuten-Limit. Lokal nur die betroffenen Ordner testen, bei geteilten Bausteinen auch die ihrer Nutzer (`--reporter failures-only`, siehe `mobile.instructions.md`); die gesamte Suite prüft die CI. Wartezeiten kosten zusätzlich, weil der Agent danach den Cache neu aufbaut. Ist die gesamte Suite doch nötig, mit `run_in_background` starten und erst nach dem Ende weiterarbeiten.
- **Übergaben zwischen Sessions.** Fachliche Planung und Umsetzung getrennt halten: nach vollständigem Refinement Issue-Delivery in einer neuen Session empfehlen. Bei langen Batches eine kurze Übergabe mit Issue, Worktree/Branch, PR/Head, Befunden, Checks/Sonar und Retro-Status bereitstellen. Keine neuen Sessions oder Top-Level-Threads selbstständig starten; der Nutzer entscheidet über den Wechsel. Regeln stehen in deliver-issues.

## 2. iOS und nativer Code

- **Swift wird nur in der CI gebaut.** Auf dem Linux-Host gibt es keinen Swift-Compiler. Jede Swift-Änderung zeilenweise reviewen, bevor gepusht wird.
- **Main-Actor-Falle:** Ein `@MainActor`-Initialisierer als Standardargument (`init(x: Foo = Foo())`) kompiliert nicht, weil Standardargumente nicht auf dem Main Actor laufen. Stattdessen Optional übergeben und im Initialisierer erzeugen: `self.x = x ?? Foo()`.
- **Swift-Compilerverhalten nur mit Beleg festhalten** (allgemein: Abschnitt 8, Ursachen belegen). Belegt ist eine Swift-Regel erst durch einen roten CI-Lauf oder gleichartigen Code, der auf `main` baut; vorher nach Gegenbeispielen suchen. Gegenbeispiel zur verworfenen Regel „`guard let x` darf eine lokale Variable `x` nicht verdecken“: `let window = …` gefolgt von `guard let window else { return nil }` in `GainerMobilePlatform.readSleep`, grün gebaut für `aa95c44`. Belegt ist damit der `let`-Fall; für `var` gibt es noch keinen Beleg.
- **Neue Swift-Dateien** müssen in `Runner.xcodeproj/project.pbxproj` eingetragen werden (PBXBuildFile, PBXFileReference, Gruppe, Sources-Phase). Das Projekt synchronisiert Ordner nicht automatisch.
- **Pigeon:** Nach jeder Änderung an `pigeons/mobile_platform_api.dart` neu generieren und **die generierte Dart-Datei formatieren**. Die CI prüft `dart format --set-exit-if-changed lib test pigeons` inklusive generiertem Code.
- **HealthKit lehnt Zeiträume ab, die in der Zukunft enden.** „Bis heute“ endet jetzt, nicht um Mitternacht.
- **Live Activities** können in den iOS-Einstellungen aus sein. Nie dauerhaft aufgeben („nicht verfügbar“-Flag für die ganze Sitzung), sondern bei Rückkehr in die App erneut prüfen und dem Nutzer einen Hinweis mit Weg in die Einstellungen zeigen.
- **Sheets mit Textfeldern** brauchen den Tastaturabstand (`GainerKeyboardInset` bzw. `showGainerSheet`). Ohne ihn liegt die Tastatur über dem Feld.

## 3. Tests und visuelle Kontrolle

- **Goldens zeigen Blockschrift.** Für Layout-Entscheidungen lesbare Vorschauen erzeugen: `cd apps/mobile && tool/preview_goldens.sh test/ui/<bereich>`. Danach `rm -rf test/zz_preview`.
- **`failures/`-Ordner nie committen.** Sie stehen in `.gitignore`. Trotzdem nach `--update-goldens` prüfen, dass nur echte Goldens im Diff sind.
- **Textgröße 2 testen.** Zeilen mit Beschriftung, Eingabe und Einheit laufen sonst über. Bei großer Schrift Beschriftung über die Eingabe stapeln.
  - Überlauf-Tests in Listen scrollen jede geprüfte Zeile mit `scrollUntilVisible` ins Bild und prüfen danach `findsOneWidget`. Lazy-Listen bauen Zeilen außerhalb des Bildes nicht, ein Test ohne Scrollen ist sonst grün, obwohl die unteren Zeilen überlaufen. Liegen mehrere Scrollables im Baum (Sheet über Screen, horizontale Listen), einen vertikalen `scrollable:`-Finder übergeben.
  - Neben 2,0 auch einen Wert knapp unter der Stapel-Schwelle des Widgets testen. Die Schwelle steht im Code und unterscheidet sich je Widget (`> 1.4`, `>= 1.5` …), z. B. bei `> 1.5` mit 1,3 und 1,5. Texte in einer `Row` stehen in `Flexible` (ohne `maxLines: 1`), damit sie auch unterhalb der Schwelle umbrechen.
- **`AppLifecycleListener` im Code** braucht in reinen `test()`-Tests `TestWidgetsFlutterBinding.ensureInitialized()`.
- **Wenn ein Screen entfällt,** auch die Liste erwarteter Screenshots in `scripts/Verify-Mobile.ps1` anpassen. Die Aufnahme (`-Phase UiCapture`) ist in der CI seit Ende November 2026 ausgesetzt (Simulator-Hänger bei `flutter drive` und `simctl terminate`); wer sie wieder einschaltet, braucht die Liste aktuell.
- **Zahlen in Specs nachrechnen.** Ein Beispiel „80 % von 80 kg → 62,5 kg“ widersprach der eigenen Rundungsregel (richtig: 65 kg).

## 4. CI, PRs und Deploy

- **„Bereit“ erst nach `python3 scripts/pr_wait.py <pr> --once` mit Exit 0.** Sonar meldet sich erst nach der CI, ein Wake-up bei grünen Checks kann also vor der Sonar-Analyse des neuen Heads kommen; „behind“ meldet T3 nicht. Das Skript liest Checks, das Sonar-Gate mit jedem offenen Issue und Hotspot für genau diesen Head, Konflikte, Rückstand zu `main` und neue Kommentare. Ohne T3 wartet `python3 scripts/pr_wait.py <pr> --timeout 110` im Hintergrund und endet beim ersten Handlungsbedarf.
- **Basis eines PRs umhängen startet keine Checks.** Nach `base`-Wechsel `main` in den Branch mergen und pushen.
- **Die OpenAPI-Prüfung vergleicht gegen den ersten Elternteil des Merge-Refs** (`git rev-parse HEAD^1`, also den `main`-Stand beim Erzeugen des Merge-Refs), nicht gegen `pull_request.base.sha`. `accepted-breaking-changes.json` erst leeren, wenn alle offenen PRs `main` nach dem Vertragsbruch enthalten. Ein Re-Run desselben Laufs nutzt den alten Merge-Commit und bleibt veraltet; dann einen neuen Lauf auslösen (Push oder `main` in den Branch mergen).
- **`gh pr edit` und `gh issue view` scheitern hier** mit einem GraphQL-Fehler zu „Projects (classic)“ (gh 2.46.0). Stattdessen REST nutzen: lesen mit `gh api repos/PlaySkyHD/Gainer/issues/<n> --jq .body`, ändern mit `gh api -X PATCH repos/PlaySkyHD/Gainer/pulls/<n> -F body=@<datei>` (oder `-f title=...`).
- **Simulator-Timeouts** („Insufficient internal simulator boot phase budget“) sind Infrastruktur. Den fehlgeschlagenen Job neu starten (`gh run rerun <id> --failed`), keinen Code ändern.
- **Sonar-Fehler lesen, nicht raten.** Die Agents sehen das Gate nicht, die öffentliche API schon. Bedingungen: `curl -s "https://sonarcloud.io/api/qualitygates/project_status?projectKey=playskyhd_gainer_backend&pullRequest=<n>"`; Befunde: `curl -s "https://sonarcloud.io/api/issues/search?componentKeys=playskyhd_gainer_backend&pullRequest=<n>&resolved=false"`; Security-Hotspots (fehlen in `issues/search`): `curl -s "https://sonarcloud.io/api/hotspots/search?projectKey=playskyhd_gainer_backend&pullRequest=<n>"`; Treffer je Zeile: `curl -s "https://sonarcloud.io/api/sources/lines?key=playskyhd_gainer_backend:<pfad>&pullRequest=<n>"`. Für die App dieselben Aufrufe mit `playskyhd_gainer_app`; ihre Schwellen zeigt `project_status`. Die Backend-Regeln stehen in `backend.instructions.md`, Abschnitt „Code“.
- **Deploy sofort auslösen, nicht in einem Warte-Befehl verketten.** Hintergrundbefehle sterben, wenn die Sitzung endet. Nach dem Merge direkt `gh workflow run mobile.yml --ref main -f build_signed_ipa=false -f upload_testflight=true` ausführen und mit `gh run list` bestätigen, dass der Lauf existiert.
- **Das Environment `ios-beta`** hat keine Freigabepflicht mehr, nur noch die Regel „nur `main`“. Kein Freigabeschritt nötig.
- **TestFlight braucht nach dem Upload 10–30 Minuten**, bis der Build auf dem Gerät erscheint. Das ist kein Fehler.
- **Datenbank immer über Docker, nie nativ.** Integrationstests starten Postgres per Testcontainers in Docker.
  - Aufruf: `sg docker -c 'dotnet test …'`. Das gilt auch für `docker compose config` und alle anderen Docker-Befehle, weil die Shell meist älter ist als die Mitgliedschaft in der Gruppe `docker`.
  - Schlägt `docker ps` ohne `sg` fehl, ist das kein Grund für einen Workaround. Kein lokales Postgres, kein `apt install`, kein Dienst auf dem Host.
  - Geht es auch mit `sg docker` nicht, beim Nutzer nachfragen.
- **EF-Migrationen nach `dotnet ef migrations add` mit `dotnet format` nachziehen.** Generierte Dateien haben BOM und Block-Namespace, die CI prüft `--verify-no-changes`. Startprojekt ist `src/Gainer.Infrastructure` (dort liegt die Design-Time-Factory).
- **Git-Hooks** liegen in `.githooks/` (Formatierung bei Commit und Push, etwa 2 s). Ein Hook-Fehler nennt den Befehl zum Beheben; nie mit `--no-verify` umgehen. Einrichtung je Clone: `git config core.hooksPath .githooks`.
- **`git pull --ff-only`** auf `main` verwenden. Nie `git restore`, `git stash` oder `git reset --hard`.
- **History von `main` nur mit Backup und Vorher-nachher-Vergleich umschreiben.**
  - Vorher `git clone --mirror` als Backup, umgeschrieben wird in einem separaten Clone. Kein `--prune-empty`, das entfernt absichtlich leere Commits (z. B. „ci: trigger checks …“).
  - Anzahl der Commits und Merges sowie die Betreffzeilen vorher und nachher vergleichen.
  - Offene PRs vorher mergen oder schließen. GitHub schließt sie beim Force-Push automatisch und öffnet sie nach dem Force-Push des Branches nicht wieder, ein neuer PR ist nötig.
  - Das Ruleset nur für den Push deaktivieren, mit `git push --force-with-lease=main:<alter-sha>` pushen und das Ruleset sofort wieder aktivieren.
  - `refs/pull/*` halten alte Commits auf GitHub weiter sichtbar. Löschen kann nur der GitHub Support.

## 5. Produkt und Design

- **Der Nutzer bewertet auf dem Gerät, nicht anhand von Goldens.** Erst Geräte-Screenshots zeigten: Sheets in voller Höhe, überladene Übersichten, doppelte Überschriften, unklare Zahlen ohne Beschriftung.
- **Maßstab ist der Trainings-Tab:** großer Titel ohne Untertitel, Aktionen in der Toolbar, gruppierte Karten, Wischen zum Löschen, Kontext-Sheet per langem Drücken, Sheets mit Griff und passender Höhe, wenig Text. Jede Karte hat eine Aufgabe.
- **Zahlen deutsch formatieren** (Komma, Tausenderpunkt, keine überflüssigen Nachkommastellen) und **immer beschriften** (z. B. „1RM 101,3 kg“).
- **Nichts anbieten, was nicht funktionieren kann.** Buttons, die in einem Zustand nur einen Fehler erzeugen (Gerätewechsel ohne Daten, „erneut senden“ für nicht wiederholbare Fehler, „Serverstand nutzen“ ohne Serverstand), werden deaktiviert oder ausgeblendet und der Grund wird erklärt.

- **Screens nur einmal öffnen.** Vollbilder, die von außen (Live Activity, Widget) oder nach einer Wartezeit geöffnet werden, laufen über `pushSingleInstance` (`lib/ui/core/navigation/single_instance_route.dart`). Sonst liegt eine zweite Instanz mit altem Stand darunter, die beim Schließen wieder erscheint und beim Speichern neuere Werte überschreiben kann.
- **Prüfen-dann-Anlegen serialisieren.** Ein Doppeltipp startet asynchrone Abläufe zweimal. Abläufe wie „kein aktives Training → anlegen“ brauchen eine Warteschlange oder einen gemeinsamen laufenden Future; Flutter verhindert nur das doppelte Pushen synchroner Taps.

- **MCP mitziehen.** Der MCP-Server soll alles liefern, was die App zeigt, und alles schreiben können, was sie erfasst. Nach der Einführung (#360) fehlte vieles, weil Kennzahlen wie Trends, Muskelkarte, Heatmap und Durchschnitte nur in Dart gerechnet wurden und Einstellungen wie Cardio-Zonen oder Wasserziel nur auf dem Gerät lagen. Das Nachziehen kostete mehrere PRs (#363, #364 und folgende). Neue Funktionen erweitern deshalb im selben PR das MCP-Tool, die Spec `ai-connector` und `ConnectorFlowTests`. Seit #394 schreibt der Server auch: Schreibt er einen neuen Ressourcentyp, braucht der Drei-Wege-Merge der App (`three_way_merge.dart`) Regeln für diesen Typ, und `IConnectorWriter.WriteAsync` verlangt das Sync-Protokoll, ab dem die App ihn zusammenführt.

## 6. Sync

- **Ein wartender Stand je Ressource.** Zwischenschritte (gestartet → geändert → beendet) einzeln nachzuspielen erzeugt Konflikte, sobald ein früher Schritt hängt. Neue Änderungen fassen den noch nicht gesendeten Eintrag zusammen.
- **Einzelschreiber-Modell sichtbar machen.** Ist das Gerät nicht Schreibgerät, muss der Nutzer das sofort sehen und übernehmen können. Sonst sammeln sich unbemerkt Änderungen.
- **Abhängigkeiten zuerst senden** (Übung vor Training). Fehlende Referenzen sind kein Konflikt, sondern ein Grund zu warten.
- **Kindzeilen ersetzen: Löschen zuerst speichern.** Handler, die alle Unterzeilen ersetzen und dabei dieselben IDs wiederverwenden (Ernährungseinträge, Gerichtskomponenten, Trainingssätze), müssen das Entfernen mit `SaveChanges` abschließen, bevor sie die neuen Zeilen anlegen, beides in einer Transaktion. EF Core ordnet die Befehle sonst so, dass eindeutige Indizes wie Mahlzeit + Position kurzzeitig doppelt belegt sind. Löschen des ersten Eintrags, Einfügen oben oder Tauschen scheitern dann.
- **Datenbankfehler nicht als Versionskonflikt tarnen.** Ein Unique-Fehler, den der Server als `stale_base_version` meldet, erscheint in der App als „neuere Version auf dem Server“, auch mit nur einem Gerät. Die Selbstheilung greift nicht, weil der lokale Stand genau der abgelehnte ist. Bei unerklärlichen Konflikten den Ablauf als Integrationstest gegen Postgres nachstellen, bevor am Client gesucht wird.
- **Abgeleitete Logik bei neuen Features prüfen.** Vorwerte wurden nach Position zugeordnet; mit Aufwärmsätzen verrutschten sie. Zuordnung jetzt nach Position innerhalb des Satztyps.
- **Neue Sync-Ressource ⇒ Protokollversion erhöhen.** Ausgelieferte Apps brechen den Pull bei einem unbekannten Ressourcentyp ab und rücken den Cursor nicht vor. Der Sync aller alten Geräte des Kontos stünde dann still. Den neuen Typ in `SyncResourceProtocol` mit Mindestprotokoll eintragen und `SyncProtocol.CurrentVersion` sowie `nativeSyncProtocolVersion` erhöhen. Registrierung und Pull antworten alten Clients dann mit `upgrade_required` (Beispiel: Wasser, Protokoll 4).

## 7. Agent-Konfiguration

- **Quelle ist `.agents/`.** Skills liegen in `.agents/skills/<name>/SKILL.md`, Instructions in `.agents/instructions/`. `.claude/skills/<name>` und `.claude/rules/<name>.md` sind relative Symlinks darauf; nie Kopien anlegen.
- **Instructions:** `backend`, `mobile` und `security` gelten beim Programmieren, `code-review` nur beim Review (Skill `gainer-review`). Sie beschreiben Gainer-Konventionen in wenigen Zeilen; Fallstricke gehören in diese Datei. Keine allgemeinen Vorlagen aus anderen Projekten übernehmen: Die frühere Sammlung verlangte Azure Tables statt EF Core und englische Specs.
- **Skill-Schichten:** Aufrufregeln und Zuständigkeiten stehen in [.agents/skills/architecture.md](../.agents/skills/architecture.md), der prüfbare Graph in layers.json. Ein Skill darf nur Skills tieferer Schichten aufrufen. `deliver-issue` liefert ein Issue, `deliver-issues` eine feste Auswahl. Die frühere Orchestrierung ist in deliver-issues aufgegangen.
- **Retro nach fachlichen Skills.** Nach Ideenaufnahme, Refinement und weiteren abgeschlossenen fachlichen Schritten läuft eine Retro, auch ohne PR. Der zuständige höhere Aufrufer führt sie aus; eigenständige Aufträge unter L5 über run-with-retro. Abschluss-IDs verhindern doppelte Retros, technische Hilfsschritte und CI-Wake-ups erhalten keine eigene. Regeln: [.agents/skills/domain-completion.md](../.agents/skills/domain-completion.md). Neue agent-retro-Issues bleiben außerhalb der laufenden Auswahl.
- **Neuer Skill:** in `.agents/skills/` anlegen, dann `ln -s ../../.agents/skills/<name> .claude/skills/<name>`. Der Ordnername muss dem `name:` im Frontmatter entsprechen.
- **Neue Instruction:** neben `applyTo` (Copilot) auch `paths:` (Claude) ins Frontmatter schreiben und nach `.claude/rules/` verlinken. Ohne `paths:` lädt Claude die Regel in jede Sitzung.

## 8. Arbeitsweise, die sich bewährt hat

- Jede Änderung als OpenSpec-Change mit `openspec validate <change> --strict`, dann ein PR pro Thema.
- **Im selben PR archivieren.** Als letzten Schritt vor dem Merge übernimmt `openspec archive <change> -y` die Deltas in `openspec/specs`. Danach zusätzlich `openspec validate --specs --strict` ausführen, weil die Change-Validierung MODIFIED-Anforderungen nicht vollständig prüft (z. B. die Länge); die CI prüft das ebenfalls, mit der CLI-Version aus `tools/openspec/package.json` (Quelle der CI-Version, mit Lockdatei). Der Workflow „OpenSpec“ schlägt fehl, solange unter `openspec/changes/` ein Change außerhalb von `archive/` liegt. Bis Oktober 2026 blieben 40 Changes offen, die Specs widersprachen sich und mussten von Hand zusammengeführt werden. Deltas gehören in die passende fachliche Spec (z. B. `training-session`, `meal-tracking`), nicht in eine neue Mini-Capability je Feature. Ändert ein Feature eine bestehende Anforderung, nutze `MODIFIED` oder `REMOVED`, statt im Proposal auf einen anderen Change zu verweisen. Schlägt `openspec validate --specs --strict` nach dem Archivieren fehl, im selben PR die Haupt-Spec unter `openspec/specs/` korrigieren (maßgeblich) und den archivierten Delta unter `openspec/changes/archive/` gleich ziehen, keinen zweiten Change anlegen. Prüf-Tasks in `tasks.md` erst abhaken, wenn diese Prüfung grün war.
- **Vor jedem Merge ein unabhängiges Claude-Code-Review.** Den vollständigen aktuellen PR-Diff über den registrierten Skill code-review unabhängig prüfen lassen, auch bei Einzelarbeit; gainer-review liefert ergänzende Projektregeln und ersetzt diese Prüfung nicht. Reviewer, Task, Head-SHA und vollständige Abdeckung nachweisen. Befunde beheben oder begründet verwerfen; bei Sync, Migrationen oder Session-Sicherheit insbesondere die kritischen Fehlerpfade prüfen. Grüne CI ersetzt das Review nicht.
- Merge erst, wenn alle Checks grün sind und das Review erledigt ist. TestFlight anschließend auslösen, wenn Deployment beauftragt ist; ein reiner Issue-Delivery-Auftrag umfasst es nicht.
- Ein Subagent-Brief mit festen Regeln (graphify, keine `.gymapp/`, kein `git restore`, Format nur geänderter Dateien, Tests, Vorschau, Bericht) spart Rückfragen.
- Ursachen im Code belegen, bevor ein Fix gebaut wird (HealthKit-Ende, Schreibgerät-Registrierung, Konfliktcodes).
- **Fix an der Stelle des Aufrufs prüfen.** Ein Fix im Repository oder ViewModel braucht einen Test über die Schicht, die der Nutzer auslöst (Controller bzw. Widget), wenn dazwischen eigene Logik liegt (Deduplizierung, Erfolgsauswertung). Beispiele: `MobileAuthController._synchronizeIfWritable` ignorierte die Übernahme des Schreibrechts (#183), `_closeAfterSave` schloss das Sheet nach einem still zurückkehrenden Guard in `NutritionViewModel._run` (#184).
- **Auch die Quelle prüfen.** Kommt ein Wert von außerhalb der Schicht (Server, Scanner, Sync, nativer Code), prüft der Fix auch, ob die Quelle ihn überhaupt so liefert. Beispiel: #222 (PR #226), `NutritionLabelScanDraft.Create` verwarf 0 kcal schon vor der App.

## 9. Community-Dateien pflegen

GitHub prüft das Community-Profil (Beschreibung, README, Verhaltenskodex, Mitwirken, Lizenz, Sicherheitsrichtlinie, Issue- und PR-Vorlagen, Barrierefreiheit). Diese Dateien veralten still, wenn Features sie nicht mitziehen. Jeder PR prüft, ob er eine davon betrifft, und aktualisiert sie im selben PR:

- **`ACCESSIBILITY.md`:** neue Plattform, Sprache, Hilfstechnik, neue rein visuelle Elemente (Diagramme, Karten, Kamera) oder eine behobene bzw. neue Einschränkung.
- **`SECURITY.md`:** neue Drittdienste, Datenflüsse, Auth- oder Sync-Wege, geänderte unterstützte Versionen.
- **`.github/ISSUE_TEMPLATE/bug_report.yml`:** Die Auswahl „Bereich“ entspricht den Tabs und Bereichen der App. Neuer oder entfallener Tab → Liste anpassen.
- **`.github/pull_request_template.md`:** folgt der Definition of Done in `CONTRIBUTING.md`. Ändert sich die DoD, ändert sich die Vorlage mit.
- **`README.md`:** Funktionsliste und Architektur bleiben aktuell; die Links auf die Community-Dateien bleiben erhalten.
- **Repo-Beschreibung** (`gh repo edit --description`): bei grundlegender Änderung von Zweck, Plattform oder Stack.
- Keine persönlichen Kontaktdaten (E-Mail) in diese Dateien schreiben; Meldungen laufen über GitHub.
- Kontrolle: `https://github.com/PlaySkyHD/Gainer/community` zeigt alle Punkte grün.
