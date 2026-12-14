## MODIFIED Requirements

### Requirement: Hauptspec der Ziel-Capability ist bei paralleler Batch-Delivery ein gemeinsamer Dateibereich
Der Batch-Vertrag SHALL die Hauptspec der Ziel-Capability (`openspec/specs/<capability>/spec.md`) als gemeinsamen Dateibereich nennen, weil `openspec archive` neue Anforderungen dort am Ende anhängt. Parallele Issues derselben Ziel-Capability SHALL seriell gemergt werden, oder der Auftrag plant ein, dass ein späterer PR main nur bei einem von GitHub gemeldeten Konflikt oder roter Baum-Validierung integriert, beide Anforderungen erhält und CI, Sonar und Review am neuen Head neu belegt.

#### Scenario: Parallele Issues derselben Capability
- **GIVEN** ein Batch soll zwei Issues mit derselben Ziel-Capability parallel liefern
- **WHEN** der Agent die Dateibereiche für die Parallelisierung prüft
- **THEN** gelten beide als überlappend in `openspec/specs/<capability>/spec.md`, und der Agent mergt sie seriell oder plant das Nachintegrieren von main bei Konflikt oder roter Baum-Validierung samt neuer Belege am neuen Head ein

#### Scenario: Verschiedene Capabilities
- **GIVEN** zwei Issues mit verschiedenen Ziel-Capabilities und sonst getrennten Dateien
- **WHEN** der Agent die Dateibereiche prüft
- **THEN** begründet die Hauptspec allein keine Überlappung

## ADDED Requirements

### Requirement: Union-Merge für Hauptspecs
`.gitattributes` SHALL für `openspec/specs/**/spec.md` die Merge-Strategie `merge=union` setzen. Nach jedem lokalen Main-Merge, in dem main und Branch dieselbe Hauptspec geändert haben, SHALL der Agent `openspec validate --specs --strict` mit der gepinnten CLI ausführen und prüfen, dass `git diff origin/main HEAD -- openspec/specs` nur die Anforderungen des eigenen Changes enthält. Doppelt behaltene Zeilen SHALL er von Hand bereinigen.

#### Scenario: Beide Seiten hängen je eine Anforderung an
- **GIVEN** main und Branch hängen je eine neue Anforderung ans Ende derselben Hauptspec an
- **WHEN** der Agent main lokal in den Branch merged
- **THEN** entsteht kein Konflikt, die strikte Validierung ist grün, und beide Anforderungen bleiben erhalten

#### Scenario: Beide Seiten ändern dieselbe Anforderung
- **GIVEN** main und Branch ändern dieselbe Zeile einer Anforderung in derselben Hauptspec
- **WHEN** der Agent main lokal merged und `git diff origin/main HEAD -- openspec/specs` prüft
- **THEN** entsteht kein Konflikt, die Diff-Prüfung zeigt die Fassung aus main neben der eigenen, und der Agent bereinigt die doppelten Zeilen von Hand

### Requirement: Merge ohne Main-Integration bei konfliktfreiem Merge-Baum
Meldet GitHub für einen PR mit vollständigen Belegen `mergeable_state=clean`, obwohl main seit dem geprüften Head weitergelaufen ist, SHALL pr-delivery main nicht integrieren. Stattdessen SHALL es den Merge-Baum prüfen: `git merge-tree --write-tree origin/main <head>` endet ohne Konflikt, und `openspec validate --specs --strict` ist auf diesem Baum grün. Dann SHALL es mit `--match-head-commit` am geprüften Head mergen.

#### Scenario: Clean und Baum valide
- **GIVEN** ein PR mit vollständigen Belegen am Head, main ist weitergelaufen, und GitHub meldet `clean`
- **WHEN** `git merge-tree --write-tree` ohne Konflikt endet und die strikte Validierung des Baums grün ist
- **THEN** mergt pr-delivery mit `--match-head-commit` am geprüften Head ohne neue Runde

#### Scenario: GitHub meldet Konflikt
- **GIVEN** ein PR mit vollständigen Belegen am Head
- **WHEN** GitHub `dirty` meldet
- **THEN** integriert pr-delivery main und belegt CI, Sonar und Merge-Nachprüfung am neuen Head neu

#### Scenario: Baum-Validierung rot
- **GIVEN** GitHub meldet `clean`, und der Merge-Baum entsteht ohne Konflikt
- **WHEN** die strikte Validierung auf dem Baum fehlschlägt
- **THEN** integriert pr-delivery main, korrigiert die Spec und belegt CI, Sonar und Merge-Nachprüfung am neuen Head neu
