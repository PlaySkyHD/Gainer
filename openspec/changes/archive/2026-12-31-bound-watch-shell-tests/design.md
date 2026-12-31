# Design

## Context

`_runWithFrames` begrenzt schon die Arbeit des Koordinators, `setUpShell` schließt die Testdaten aber mit `tester.runAsync(fixture.dispose)`. `runAsync` pumpt keine Frames. Hält eine Transaktion aus der Fake-Zeit die Sperre von Drift und wartet auf echte Zeit, läuft ihre Fortsetzung erst mit dem nächsten Frame, und das Schließen wartet für immer. Das ist mit Flutter 3.47.7 nachgestellt. Ob genau dieser Weg den CI-Lauf traf, zeigt dessen Log nicht.

## Goals / Non-Goals

**Goals:** Der nachgestellte Hänger verschwindet, jeder andere Hänger der Gruppe nennt seinen Test vor dem Job-Limit.

**Non-Goals:** Schutz für andere Testdateien, Änderungen an `UiDesignFixture`.

## Decisions

- **`_runWithFrames` auch für das Schließen und das reine Lesen.** Der Helfer begrenzt auf 50 Runden und scheitert mit einem Grund. Ein eigener Helfer wäre dieselbe Schleife.
- **Zusätzlich ein Timeout von 2 Minuten je Test der Gruppe.** Er meldet auch Hänger, deren Ursache noch unbekannt ist. Die Tests brauchen zusammen wenige Sekunden. Ein Timeout für die ganze Datei träfe auch die Puls-Gruppe, die nicht betroffen ist.
- **Regressionstest mit echter Transaktion.** Ein Timer aus `Zone.root` läuft in echter Zeit, die Transaktion startet in der Fake-Zeit. Er wartet 200 ms: Das Schließen braucht damit 16 bis 17 der 50 Runden, und mit dem alten Tear-down hängt der Test weiter. Die 600 ms aus dem Issue lagen an der Grenze von `_runWithFrames` (50 Runden mit je 10 ms echter Zeit); damit scheiterten zwei von drei Läufen.

Betroffen ist nur Testcode; UI, Persistenz, Sync, API, Analytics und AI bleiben unverändert. Keine neue Dependency.

## Risks / Trade-offs

- [Ein sehr langsamer Runner braucht mehr als 50 Runden zum Schließen] → Der Test scheitert dann mit „Die Testdaten sind geschlossen.“ und bleibt nicht stumm hängen.
- [Nach einem Timeout scheitern Folgetests derselben Datei mit, weil `runAsync` noch als laufend gilt] → Die erste Meldung nennt den hängenden Test.
- [Der CI-Hänger hatte eine andere Ursache] → Der Timeout nennt beim nächsten Mal den Test.
