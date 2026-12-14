# Design

## Context

Der Schritt „Boot iOS 17+ Simulator“ ruft `./scripts/Verify-Mobile.ps1 -Phase SimulatorBoot` mit `timeout-minutes: 5` auf. Das Skript rechnet sein Budget als `270 - <bisher vergangene Sekunden>` (`Verify-Mobile.ps1:911`). In den Logs von #859 meldete das Skript meist `PHASE END name=SimulatorBoot` nach 236–252 s; Log-Zeilen kamen 25–60 s verspätet, und der Schritt endete trotzdem erst durch den Abbruch nach 300 s. Der Job hat für PRs 12 Minuten (`test_ci_budget.py`); ein grüner Lauf brauchte 10:28 min, der Boot läuft parallel zum Build in `ios-build`.

## Goals / Non-Goals

**Goals:**
- Abbruch der Aktion trotz fertigem Skript seltener machen.
- Beide unbenannten Meldungen als Infrastruktur-Muster benennen, damit pr-delivery ohne Diagnose von Hand genau einmal neu startet.

**Non-Goals:**
- Budget, Ausgabe-Puffer oder Managed-Command-Timeouts in `Verify-Mobile.ps1`.
- Job-Budget, Runner-Wechsel, Muster für den Job-Timeout.

## Decisions

- **Schrittgrenze 6 statt 5 Minuten.** 90 s Puffer über 270 s deckt die beobachteten 25–60 s Verzögerung. Mehr würde das Job-Budget von 12 Minuten aufzehren, weil nach dem Boot noch Warten auf den Build, XCTests und Aufräumen folgen. Ein längerer Boot verkürzt nur das Warten auf den Build. Alternative „internes Budget senken“: verworfen, weil der Boot auf dem 3-Kern-Runner bis zu 250 s braucht und das echte Budgetfehler häufiger machte.
- **Muster ohne Minutenzahl und ohne Label.** `The action 'Boot iOS 17+ Simulator' has timed out` passt auf die Meldung mit 5 und mit 6 Minuten; `Could not obtain simulator inventory` lässt das Label in Klammern weg.
- **ADDED statt MODIFIED.** Die erweiterte bestehende Anforderung hätte 554 Zeichen (Grenze 500). Die neue Anforderung verweist auf die bestehende für Diff-Bedingung und Rerun-Grenze; deren Szenarien bleiben unverändert gültig.
- **Kein neuer Test.** `test_ci_budget.py` prüft das Job-Budget, das unverändert bleibt. Ein Test für den Schritt-Puffer müsste die Budgetformel aus PowerShell parsen; die Kopplung steht stattdessen im Kommentar über dem Schritt. Die Workflow-Änderung belegt erst die PR-CI.

## Risks / Trade-offs

- [90 s reichen nicht immer, etwa bei einer Phase von 314 s wie in #911] → Dann greift das neue Infrastruktur-Muster mit höchstens einem Rerun.
- [Der PR ändert selbst `mobile.yml`] → Ein Simulator-Fehler im eigenen PR ist zuerst am Diff zu prüfen; die Änderung betrifft nur die Schrittgrenze.
