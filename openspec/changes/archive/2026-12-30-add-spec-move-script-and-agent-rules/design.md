# Design

## Skript

- **Blockgrenzen:** Ein Block reicht von `### Requirement: <Name>` bis vor die nächste Überschrift der Ebene 2 oder 3 oder das Dateiende. Überschriften in Codeblöcken zählen nicht. Namen müssen nach dem Trimmen genau übereinstimmen.
- **Leerzeilen:** Der Block steht mit genau einer Leerzeile davor und danach hinter der Zielanforderung samt deren Szenarien. Die Datei endet mit genau einem Zeilenumbruch, alles andere bleibt gleich. Steht der Block schon dort, schreibt das Skript nicht und endet mit 0.
- **Fehler:** Exit 1 mit Meldung auf stderr und ohne Schreiben bei fehlender Datei, fehlendem oder mehrfachem Namen, gleichen Namen und ungültigen Argumenten.
- **Pfad:** Die Capability besteht nur aus Kleinbuchstaben, Ziffern und Bindestrichen; der aufgelöste Pfad muss unter `openspec/specs` des Arbeitsverzeichnisses liegen (Sonar S8707).
- **Zielwahl:** Sie bleibt beim Agenten, weil thematische Nähe nicht berechenbar ist.

## Regeln

- **Sync und Mobile:** Beide Regeln stehen je einmal in der Instruction, deren `paths:` den Code trifft, mit einem Vorbildtest aus #1349. Seit #1351 läuft auch Cardio über den Callback.
- **Lieferstand:** Die vollständige Bedingung steht in `pr-delivery`. `read-pull-request` nennt nur das Lesen und die Vertrauensgrenze (`OWNER`, `MEMBER`, `COLLABORATOR`), denn jeder kann im öffentlichen Repository einen gleichlautenden Kommentar schreiben. Der lokale Laufdatensatz bleibt; er enthält Angaben, die nicht an den PR gehören.

## Verworfen

- `openspec archive` umhüllen: Die gepinnte CLI bleibt unverändert.
- Laufdatensatz im Repository oder PR-Body: lokale Angaben, und der Body gehört der Beschreibung.
