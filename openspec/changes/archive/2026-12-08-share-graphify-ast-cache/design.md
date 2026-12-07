# Design

## Context

Siehe proposal.md. Der Helfer prüft das Ignore, holt `graphify-out/session-start.lock` und ruft dann synchron `graphify extract . --code-only --no-cluster --max-workers 2` auf. Der AST-Cache von Graphify ist an Dateiinhalt und relativen Pfad gebunden und damit zwischen Checkouts desselben Repositorys übertragbar. Einträge werden atomar geschrieben; ein unlesbarer Eintrag gilt beim Laden als Fehlschlag und wird neu extrahiert.

## Goals / Non-Goals

**Goals:** Kaltstart in frischen Worktrees deutlich unter das Startfenster bringen, ohne den synchronen Vertrag aufzugeben.

**Non-Goals:** Hintergrundaufbau, Timeout-Änderungen, weitere Cache-Quellen.

## Decisions

- **Quelle aus Git:** Hauptcheckout = Elternverzeichnis von `git rev-parse --path-format=absolute --git-common-dir`. Keine Host-Pfade. Ist die Quelle gleich der aktuellen Wurzel (Hauptcheckout selbst), wird nichts kopiert.
- **Kopie statt Hardlink:** `shutil.copytree` in ein noch nicht existierendes Ziel. Hardlinks sparen kaum Zeit, teilen aber Inodes zwischen Worktrees.
- **Nur `cache/ast`:** Der Graph wird im Worktree immer aus dem eigenen Code gebaut.
- **Fehler tolerieren:** Git- oder Dateisystemfehler bei der Übernahme werden ins Session-Log geschrieben; danach läuft der Extract kalt. Ein halb kopierter Cache wird vor dem Extract entfernt, damit nicht ein unvollständiger Stand als vollständig gilt (Graphify würde fehlende Einträge ohnehin neu extrahieren).
- **Kontext:** Nach erfolgreicher Übernahme ergänzt der Erfolgskontext „(AST-Cache aus Hauptcheckout übernommen)“.

Verworfen: Hintergrundaufbau (bricht den synchronen Vertrag), Startfenster des Hosts erhöhen (host-spezifisch), Suche über alle Worktrees (teuer).

## Risks / Trade-offs

- [Hauptcheckout schreibt gleichzeitig in seinen Cache] → Einträge werden dort atomar ersetzt; ein unlesbarer Eintrag führt nur zu einer erneuten Extraktion dieser Datei.
- [Großer Cache (~190 MB) belegt Platz je Worktree] → Derselbe Platz entstünde beim Kaltaufbau ohnehin.
