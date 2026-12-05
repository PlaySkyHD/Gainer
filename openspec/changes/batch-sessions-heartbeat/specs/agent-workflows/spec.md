## ADDED Requirements

### Requirement: Session pro Issue im Batch
Bietet die Laufzeit Sessions mit gebundenem Worktree und PR-Watch, SHALL der Batch-Orchestrator je Issue eine solche Session mit `deliver-issue <n> --mode <modus>` und Batch-Lauf-ID auf frischem `origin/main` und eigenem Branch starten, seriell erst nach Merge und geschlossenem Issue oder endgültiger Blockade der vorherigen. Die Session SHALL den gebundenen Worktree nutzen und ihren PR selbst beobachten. Ohne diese Fähigkeit SHALL der Subagent-Weg als Rückfall gelten.

#### Scenario: Laufzeit mit Sessions und PR-Watch
- **GIVEN** ein Batch mit zwei bereiten Issues und eine Laufzeit, die Sessions mit eigenem Worktree und PR-Watch bietet
- **WHEN** der Orchestrator die Auswahl liefert
- **THEN** startet er für das erste Issue eine eigene Session, verknüpft deren PR zusätzlich bei sich, notiert die Session-ID im Laufdatensatz und startet die zweite Session erst nach Merge und geschlossenem Issue

#### Scenario: Laufzeit ohne Sessions
- **GIVEN** die Laufzeit bietet keine Sessions mit gebundenem Worktree und PR-Watch
- **WHEN** der Orchestrator ein Issue liefert
- **THEN** delegiert er es als Subagent nach dem Rückfallweg

#### Scenario: Vorheriges Issue endgültig blockiert
- **GIVEN** die Session des ersten Issues endet mit einem endgültigen Blocker ohne Merge
- **WHEN** der Orchestrator den Batch fortsetzt
- **THEN** startet er die Session des nächsten unabhängigen Issues, statt auf den Merge zu warten

### Requirement: Heartbeat bei Batches
Bietet die Laufzeit einen persistenten Scheduler, SHALL der Orchestrator zu Beginn jedes Batches einen an ihn gebundenen Heartbeat alle 30 Minuten einrichten, dessen Prompt den Laufdatensatz unter `<git-common-dir>/agent-delivery/` nennt. Er SHALL neue PRs verknüpfen, eine über 20 Minuten stille Session ohne Watch, Abschlussbericht und offene Nutzerfrage mit Stand anstoßen, nach fertigem Schritt den nächsten starten und sich nach dem Endbericht löschen. Er SHALL NOT PR-Watches ersetzen.

#### Scenario: Gestoppte Session wird angestoßen
- **GIVEN** eine Batch-Session hat ihren Turn nach einem Teilskill beendet, ohne PR-Watch und ohne Abschlussbericht, und ist seit über 20 Minuten still
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** stößt er die Session mit dem Stand aus dem Laufdatensatz an, ohne einen zweiten PR oder Worktree anzulegen

#### Scenario: Session wartet auf Nutzerantwort
- **GIVEN** eine Hybrid-Session wartet ohne PR-Watch seit über 20 Minuten auf eine Antwort des Nutzers
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** meldet er die offene Frage und stößt die Session nicht an

#### Scenario: Nach Endbericht gelöscht
- **GIVEN** der Orchestrator hat den Endbericht des Batches erstellt
- **WHEN** der Heartbeat das nächste Mal ausgelöst wird
- **THEN** löscht er sich selbst und startet keinen weiteren Schritt

### Requirement: Folgerunden nach einem Batch
Während eines Batches entstehende Issues SHALL außerhalb der laufenden Auswahl bleiben. Nur auf Nutzerwunsch SHALL der Orchestrator nach dem Endbericht eine neue Runde mit frisch eingefrorener Auswahl und eigener Lauf-ID starten.

#### Scenario: Retro-Issues aus einem laufenden Batch
- **GIVEN** während eines Batches entstehen neue Retro-Issues und der Nutzer bittet um eine Folgerunde
- **WHEN** der Endbericht des Batches vorliegt
- **THEN** startet der Orchestrator eine neue Runde mit neu eingefrorener Auswahl und neuer Lauf-ID, ohne die Issues in die abgeschlossene Runde aufzunehmen

### Requirement: Brief verbietet Turn-Ende nach Teilskill
Jeder Brief an eine Batch-Session oder einen delegierten Delivery-Lauf SHALL die Batch-Lauf-ID nennen und festlegen, dass der Lauf seinen Turn nie nach einem Teilskill beendet, sondern erst beim Warten auf den PR-Watch oder nach dem Abschlussbericht.

#### Scenario: Teilskill abgeschlossen
- **GIVEN** eine Batch-Session hat `openspec-verify-change` abgeschlossen
- **WHEN** sie den nächsten Schritt bestimmt
- **THEN** setzt sie den Lauf fort, statt ihren Turn zu beenden

## MODIFIED Requirements

### Requirement: T3-Registrierung delegierter Delivery-Läufe
Im Rückfall ohne eigene Session SHALL ein delegierter Delivery-Lauf ohne eigenen T3-Thread die PR-URL sofort, ohne Kanal spätestens in seiner Übergabe, an den Orchestrator melden, keine thread-gebundenen T3-PR-Tools aufrufen und nach dem PR-Wartefallback ohne T3 warten. Der Orchestrator SHALL den PR mit `link_pull_request` registrieren und keinen zusätzlichen Watch anlegen. Ein fehlgeschlagener T3-Aufruf im delegierten Lauf ist ein Umweg, kein Blocker.

#### Scenario: Subagent legt einen PR an
- **GIVEN** deliver-issue läuft im Rückfallweg als delegierter Subagent eines Batches
- **WHEN** der Lauf einen PR erstellt
- **THEN** gibt er die PR-URL an den Orchestrator zurück, und der Orchestrator verknüpft den PR bei T3.

#### Scenario: Verknüpfung scheitert im Orchestrator
- **GIVEN** `link_pull_request` meldet im Orchestrator, dass kein aktiver Thread-Lauf besteht
- **WHEN** die nächste Turn-Grenze erreicht ist
- **THEN** wiederholt der Orchestrator den Aufruf einmal und berichtet einen erneuten Fehler ausdrücklich.
