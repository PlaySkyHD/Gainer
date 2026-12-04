# Design

## Kontext

Das Design steht im Issue #636. Fakten der App stammen aus dem gemergten Stand von #632 (Datenschutzseite, `GAINER_PRIVACY_*`) und #634 (KI-Zustimmung, Mehr → Datenschutz).

## Entscheidungen

- **Überschriftenebene:** „Release“ ist in `deploy/RUNBOOK.md` ein `###`-Unterabschnitt von „Publish and deploy“. Ein `##`-Abschnitt direkt danach würde die folgenden Unterabschnitte („Automatic TestFlight refresh“, „Invitation links“, …) unter sich ziehen. Der neue Abschnitt ist deshalb `###` mit `####`-Unterpunkten; der Abschnitt „Automatic TestFlight refresh“ bleibt unverändert dahinter.
- **Health-Satz:** Die App fragt die Health-Freigabe nur im Bildschirm Mehr → Apple Health beim Tippen auf „Zugriff erlauben und übernehmen“ an (`health_review_screen_cupertino.dart`, `HealthActivityImporter.requestAccessAndRun`). Die Review Notes sagen deshalb, dass der Zugriff erst beim Start eines Imports angefragt wird.
- **Dialogtitel:** Die Review Notes nennen den Titel „KI-Auswertung erlauben?“, damit Prüfer den deutschen Dialog zuordnen können.
- **Zugriffslogs:** Die Datenschutzseite sagt „Der Webserver von Gainer schreibt kein Zugriffsprotokoll.“ Die Prüfung verlangt daher keine `log`-Direktive im Host-Caddy-Block oder eine angepasste Seite.

## Risiken

- Apple-Feldnamen in App Store Connect können sich ändern; die Tabelle nennt den Zweck jedes Felds.
