# Design

## Context

Siehe proposal.md – Why. `main` in `review_brief.py` löst `--base`/`--head` über `resolve_commit` auf und ersetzt die Basis durch die Merge-Base (#958). Für einen Main-Merge `H` mit Eltern `V` (Vor-Head) und `M` (main) ist diese Merge-Base `M`, auch wenn `origin/main` inzwischen weiter ist.

## Goals / Non-Goals

- Ziel: Das Skript entscheidet mechanisch zwischen reiner Merge-Nachprüfung, Merge-Nachprüfung mit Delta-Scope und voller Runde; der Reviewer liest nur, was der Merge geändert haben kann.
- Kein Ziel: Wegfall der Runde (pr-delivery Schritt 3: keine pauschale Übernahme; merge-gate und Codex brauchen einen Beleg am Head), Änderungen an CI/Sonar, #950, #873.

## Decisions

- **Eingaben:** `--merge-of <vor-head>` wird über `resolve_commit` aufgelöst. Ohne `--prior` Exit 1 mit Meldung, weil die Vorrunde dort Abdeckung und Task-ID belegt. Alte Basis `B0 = git merge-base <basis> <vor-head>`.
- **Voraussetzungen** (sonst volle Runde mit Grund): `H` hat genau zwei Eltern, `H^1 = V`, `H^2 = <basis>`; Dateiliste `B0..V` gleich `<basis>..H`.
- **Delta-Scope** (nur PR-Dateien): (a) `git show --remerge-diff --format= --name-only -z H`; (b) Schnittmenge mit `git diff --name-only B0 <basis>`; (c) Datei mit anderer PR-Änderung: gleiche Blob-Paare aus `git diff --raw` gelten als gleich, Binärdateien (`--numstat` `-`) werden nur über Blob-IDs verglichen, sonst über die `+`/`-`-Zeilen von `git diff -U0` ohne Kopf- und `@@`-Zeilen, damit verschobener Kontext keinen Delta-Eintrag erzeugt.
  - Verworfen: Gesamt-Patch-ID (verschobener Kontext am Spec-Ende ändert sie, #818, #891); Präfix-/Rest-Prüfung gegen das archivierte `ADDED`-Delta (Sonderfall nur für Hauptspecs).
- **Pfade an git:** nur aus git-Ausgaben (`-z`), mit `--literal-pathspecs`, damit Sonderzeichen keine Pathspec-Magie auslösen.
- **Brief:** „Merge-Nachprüfung“ ersetzt „Review-Scope“: Vor-Head, B0, neue Basis, Prüfergebnis, von main geänderte Dateien, Delta-Dateien mit Grund, Auftrag (Pflichtpfade mit main-Änderung anwenden, Nutzung geänderter Symbole prüfen, Delta-Dateien und Remerge-Diff lesen, unveränderten PR-Diff nicht erneut lesen). Pflichtpfade bleiben vollständig mit Vermerk. Berichtsformat verlangt Bestätigung je Delta-Datei, je von main geändertem Pflichtpfad und die übernommene Task-ID; Ketten über `--prior`.

## Risks / Trade-offs

- [Main ändert eine Regeldatei, die der PR-Diff nicht berührt] → Pflichtpfad wird als „von main geändert“ markiert und auf den PR-Diff angewendet.
- [Main ändert Code, den der PR nutzt, ohne Textkonflikt] → Auftrag (2) verlangt die Prüfung der Nutzung geänderter Symbole; CI läuft am neuen Head.
- [git < 2.36 ohne `--remerge-diff`] → git-Fehler, Exit 1; CI und Host nutzen neuere Versionen.
