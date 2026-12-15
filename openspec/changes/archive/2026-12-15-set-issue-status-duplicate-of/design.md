# Design

## Ablauf

1. Eingabeprüfung vor jedem Lesen: `--duplicate-of` muss positiv und ungleich `--issue` sein (`ValueError`, Exit 1).
2. Snapshot lesen, Ziel auflösen. `--duplicate-of` bei einem Ziel außerhalb der Kategorie `duplicate` ergibt `ValueError`.
3. Besitzprüfung und „Status passt bereits“ wie bisher. Steht das Issue schon auf Duplicate, meldet das Skript `unchanged`; mit `--duplicate-of` muss zusätzlich das vermerkte Original passen, sonst Fehler.
4. Neuer Guard für Ziel `duplicate`: ohne `--duplicate-of` oder bei geschlossenem Issue `Blocked` (Exit 2). Das Verhalten von `closeIssue` auf geschlossenen Issues ist nicht belegt; der Aufrufer kann vorher bewusst wieder öffnen.
5. Original per GraphQL im selben Repository lesen (Node-ID); nicht gefunden ergibt `ValueError`. Das geschieht auch bei `--dry-run`, damit der Probelauf das Original prüft.
6. Schreiben über `closeIssue(input:{issueId, stateReason: DUPLICATE, duplicateIssueId})` statt `setIssueStatus`.
7. Unabhängig neu lesen; erwartet sind `CLOSED`, Status Duplicate und `duplicateOf.id` gleich der Node-ID des Originals; Vergleich über die Node-ID, damit ein gleichnummeriertes Issue eines anderen Repositorys nicht passt. Auch „Status passt bereits“ verlangt bei Duplicate ein vermerktes Original (mit `--duplicate-of` genau dieses). Die Ausgabe enthält `duplicateOf` für Duplicate-Ziele.

## Entscheidungen

- Kein eigenes Skript: Guards und Verifikation gehören zu set-issue-status.
- `gh issue close` scheidet aus, weil `--reason` nur `completed|not planned` kennt.
- Die Kategorie (`duplicate`) statt des Namens entscheidet, damit ein umbenannter Status gleich behandelt wird.
