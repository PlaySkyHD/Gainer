# Design

## Context

Siehe proposal.md. Der Swift-Analyzer von Sonar ist nicht quelloffen. Belegt ist nach Issue #1210 nur beobachtetes Verhalten: Er meldet eine leere `func` an der öffnenden Klammer des Rumpfs, nicht aber `init() {}`, leere Closures als Argument oder `*.g.swift`. Ein Kommentar im Rumpf genügt ihm.

## Goals / Non-Goals

- Ziel: leere Funktionen vor dem Push und früh in der CI melden, mit denselben Stellen wie Sonar.
- Kein Ziel: ein Swift-Parser oder weitere Swift-Regeln.

## Decisions

- **Durchlauf über `func` und Klammern:** Er überspringt alles innerhalb der Parameterliste. Ein Defaultwert `{}` oder `{ 1 }` löst so keinen Befund aus und verdeckt keinen leeren Rumpf. Kommentare und Stringliterale nimmt er als Ganzes, damit Klammern und das Wort „func“ darin nicht zählen.
- **Verworfen, ein einzelner regulärer Ausdruck:** Er meldet Defaultwerte und Kommentarzeilen mit „func“, übersieht leere Rümpfe hinter `{ 1 }` und hat benachbarte Quantoren mit gemeinsamen Zeichen (`python:S8786`).
- **Enger als der Name der Sonar-Regel:** `deinit {}` und leere Accessoren bleiben ohne Befund, weil kein Sonar-Befund als Beleg vorliegt.
- **Testdateien werden geprüft:** Sonar indexiert `ios/RunnerTests`.
- **Bestehendes Skript statt eines neuen:** Die CI ruft es im Job `flutter-checks` schon auf.

## Risks / Trade-offs

- [Verschachtelte Blockkommentare, Raw-Strings `#"…"#` und Regex-Literale werden nicht eigens erkannt] → kommen im Bestand nicht als Treffer vor; ein Swift-Parser lohnt dafür nicht.
