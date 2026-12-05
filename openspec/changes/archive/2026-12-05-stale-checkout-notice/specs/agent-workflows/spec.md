## ADDED Requirements

### Requirement: Hinweis auf veralteten Checkout bei Sessionstart
Claude und Codex SHALL bei SessionStart neben dem Graph-Helfer einen lesenden Helfer ausführen, der origin/main ohne Force holt und dem Arbeitsbaum fehlende main-Commits samt Anzahl, HEAD- und origin/main-SHA als Kontext meldet. Ohne fehlende Commits SHALL er nichts ausgeben. Fehler SHALL er als „Aktualität nicht bestätigt“ melden. Er MUST mit Exit 0 enden und darf Checkout, Index und Dateien nicht ändern.

#### Scenario: Checkout liegt hinter origin/main
- **GIVEN** ein sauberer main-Checkout, dem ein Commit von origin/main fehlt
- **WHEN** eine Session startet
- **THEN** meldet der Helfer „1 Commits hinter origin/main“ mit beiden SHAs als Kontext und lässt HEAD, Branch und Arbeitsdateien unverändert.

#### Scenario: Aktueller oder main-enthaltender Stand
- **GIVEN** HEAD enthält origin/main, auch als Feature-Branch mit eigenen Commits
- **WHEN** eine Session startet
- **THEN** gibt der Helfer nichts aus.

#### Scenario: Divergenz
- **GIVEN** HEAD hat eigene Commits und origin/main enthält Commits, die HEAD fehlen
- **WHEN** eine Session startet
- **THEN** nennt der Hinweis fehlende und eigene Commits und behauptet keinen Fast-forward.

#### Scenario: Aktualität nicht prüfbar
- **GIVEN** Fetch scheitert oder läuft in den Timeout, origin/main oder Git fehlt, das Verzeichnis ist kein Repository oder das Ereignis ist ungültig
- **WHEN** der Helfer läuft
- **THEN** meldet er eine sichtbare Warnung ohne Remote-URL oder Git-Fehlerausgabe und endet mit Exit 0.

### Requirement: Geprüfte Skillbasis vor Batch-Preflight
Ein Batch SHALL vor Read/Refinement Git-Wurzel und HEAD seiner Skillquelle mit frisch geholtem origin/main vergleichen. Nur einen sauberen main-Checkout ohne fremde laufende Arbeit DARF er per `git merge --ff-only origin/main` vorspulen. Bei Dirty-Stand, fremder Arbeit, Feature-Branch mit fehlenden main-Commits, Divergenz oder Fetchfehler SHALL er mit Stand blockieren. Nach einem Fast-forward SHALL er Skills neu laden und `graphify update .` ausführen.

#### Scenario: Sauberer main liegt zurück
- **GIVEN** die Skillquelle ist ein sauberer main-Checkout ohne fremde Arbeit und liegt hinter origin/main
- **WHEN** der Batch startet
- **THEN** spult er per Fast-forward vor, lädt die betroffenen Skills neu und aktualisiert den Graphen vor Graph-Navigation.

#### Scenario: Skillbasis nicht sicher aktualisierbar
- **GIVEN** die Skillquelle hat uncommittete Änderungen, ist ein Feature-Branch mit fehlenden main-Commits, divergiert oder der Fetch scheitert
- **WHEN** der Batch startet
- **THEN** blockiert er vor dem Preflight mit konkretem Stand und führt keinen Merge aus.
