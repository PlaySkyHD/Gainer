# Design

## Context

Sonar nennt zu jedem Befund den Zuschlag je Token. Alle 57 Befunde zu `dart:S3776` aus PRs des Projekts `playskyhd_gainer_app` wurden mit dem Paket am selben Dateistand verglichen: 51 stimmen exakt. In #1296, #653 und #384 zählt Sonar ein `?:` in einer Bedingung eine Ebene tiefer (16 statt 15). In drei Befunden aus #467 zählt das Paket jedes `when`, Sonar nicht (25/26, 16/18, 17/18).

## Goals / Non-Goals

**Goals:** derselbe Wert wie Sonar in allen beobachteten Fällen.

**Non-Goals:** nicht beobachtete Fälle nachbilden. Der Analyzer ist nicht quelloffen.

## Decisions

- **Korrektur statt eigener Zählung:** Ein Visitor sammelt nur die Abweichungen je Deklaration. Verworfen: Fork oder eigener Zähler, mehr Code ohne besseres Ergebnis.
- **Zuordnung über die Reihenfolge der Deklarationen:** Der Visitor besucht dieselben Deklarationen und Teile (Parameter, Initialisierer, Rumpf) wie das Paket. Weicht die Anzahl ab, endet der Check mit einem Fehler. Verworfen: Zuordnung über die Startzeile; sie verfehlte Enum-Methoden und vermischte Deklarationen derselben Zeile.
- **`else if` und `if` in Collections** folgen der Regel für `if`, obwohl `?:` in ihrer Bedingung nicht beobachtet ist: Sonar behandelt beide Formen sonst gleich. Ein Irrtum meldet höchstens lokal zu streng.
- Lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Sonar ändert seine Zählweise] → Sonar bleibt verbindlich; der Kommentar im Code nennt die Belege.
- [Bestand auf `main` wird rot] → geprüft mit `--all`: kein Verstoß.
