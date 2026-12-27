# Design

## Context

`gh_api` ist der gemeinsame Leseweg von `pr_wait.py`, `ci_test_results.py` und `gitar_unrecognized.py`. Sonar verfolgt die PR-Nummer aus `ci_test_results.py` bis `subprocess.run`. Sie wird als Ganzzahl gelesen und steht hinter `repos/`, ist also praktisch kaum ausnutzbar.

## Goals / Non-Goals

- Ziel: eine Prüfung für alle Aufrufer, die Sonars Empfehlung für S8705 (Regex vor dem Aufruf) folgt.
- Kein Ziel: weitere `gh`-Aufrufe umbauen oder den Befund als false positive schließen.

## Decisions

- **Prüfung in `gh_api` statt je Aufrufer:** Neue Aufrufer sind ohne eigenes Zutun geschützt.
- **Erlaubte Pfade statt verbotener Zeichen:** `user` oder `repos/` mit `[\w./?&=+@#%:,-]`. Der feste Anfang schließt Optionen und fremde URLs aus, die Zeichenklasse Leerraum und Platzhalter wie `{owner}`. `:` ist nötig, weil `gitar_unrecognized.py` einen Zeitstempel als `since` übergibt.
- **`ValueError`:** gehört zu `READ_FAILURES`; die Aufrufer melden es wie jeden anderen Lesefehler.

## Risks / Trade-offs

- [Ein Basis-Branch enthält ein nicht erlaubtes Zeichen] → `read_base_drift` meldet den Vergleich als nicht lesbar, der übrige Bericht bleibt. Die Basis ist hier `main`.
- [Sonar erkennt die Prüfung nicht an] → zeigt sich erst in der Analyse von `main`; Nachweis nach Merge im Issue.
