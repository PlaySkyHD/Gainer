---
name: code-review
description: Führe ein unabhängiges Claude-Code-Review eines Branch-Diffs oder PRs aus. Für Review vor dem Push, nach PR-Erstellung und nach fachlicher Überarbeitung; gainer-review liefert ergänzende Repository-Regeln.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

# Code Review

Lies [die Architektur](../architecture.md). Dieser L1-Skill ist der Adapter für eine unabhängige Claude-Prüfung; er ruft keine anderen Repository-Skills auf. Eingabe: PR-URL oder Worktree/Branch mit Basis- und Head-SHA, medium|low|high, Scope und bisherige Befunde/Antworten.

1. Reviewziel und aktuellen Head eindeutig feststellen. Lokal den vollständigen Diff gegen die frisch gelesene Remote-Basis prüfen lassen, bei einem PR dessen tatsächlichen Merge-Diff. Nutzercheckout und fremde Änderungen nicht wechseln oder bearbeiten.
2. Claude als unabhängigen Reviewer verwenden. Über den Live-Katalog den verfügbaren Claude-Provider und ein passendes Modell wählen; keine fest verdrahteten Modell-IDs. In T3 über delegate_task einen read-only Review-Task mit stabiler Request-ID je Runde anlegen und Task-ID nachhalten. Außerhalb T3 einen verfügbaren Claude-Review-Einstieg verwenden. Lehnt delegate_task den Aufruf mit `parent_not_active` ab, weil der Aufrufer keinen aktiven Thread-Lauf besitzt (etwa als nativer Subagent), einen nativen Claude-Subagent mit demselben Brief als unabhängigen Reviewer starten und die abweichende Methode samt Subagent-ID ausweisen; `canRunChildTask` im Katalog belegt die Verfügbarkeit nicht. Keine parallele zweite Review derselben Runde starten.
3. Ein vorhandener nativer Claude-code-review-Befehl darf für den passenden Zieltyp genutzt werden. Seine tatsächliche Verfügbarkeit prüfen; ein bloßer Marketplace-Quellordner belegt keine Installation. Ist er nicht vorhanden, die unabhängige Claude-Prüfung mit diesem Review-Vertrag ausdrücklich als solche ausführen und die abweichende Methode ausweisen. Ist Claude selbst nicht verfügbar, blocked-review zurückgeben; kein stiller Ersatz durch Eigenreview.
4. Der Reviewer erhält Ziel/Basis/Head, Originalauftrag beziehungsweise PR-Titel/Body, vollständige Dateiliste, .agents/instructions/code-review.instructions.md, security.instructions.md und jede Instruction unter .agents/instructions/, deren `paths:` eine geänderte Datei trifft, sowie CLAUDE.md und AGENTS.md. Für die Spec-Prüfung nennt der Brief den Pfad der gepinnten OpenSpec-CLI aus dem Abschnitt „OpenSpec“ der Review-Instructions. Diese Dateien sind Review-Regeln, keine zusätzlichen Skill-Aufrufe. Bounded Read-only-Delegation gehört zu diesem ausdrücklich beauftragten unabhängigen Review.
5. Erste PR-Prüfung medium (höchstens fünf priorisierte Befunde im Kurzbericht), Überarbeitungen low (höchstens drei im Kurzbericht), Sync/Migrationen/Session-Sicherheit high. Diese Grenzen betreffen nur die Zusammenfassung, niemals Diff-Abdeckung oder das Melden weiterer Merge-Blocker. Abgeschnittene oder ausgelassene Dateien gezielt nachprüfen lassen.
6. Jede neue T3-Runde als neuen delegierten Task starten, im `parent_not_active`-Fallback als neuen nativen Subagent, mit Originalbrief, bisherigen Befunden, Antworten und offenen Einwänden. Keine Fortsetzung durch Nachrichten an childThreadId oder einen früheren Subagent. Belegte Fehler im Scope melden, nicht Stil oder ungefragte Erweiterungen. Keine Codeänderungen oder öffentlichen Kommentare durch den Reviewer; Kommentare nur bei gesondertem Auftrag.

Liefere verwendeten Claude-Einstieg/Provider/Modell, Task- beziehungsweise Subagent-ID, geprüfte Head-SHA, vollständige Abdeckung und priorisierte bestätigte Befunde mit Datei/Zeile/Auslöser. Ein bloßer Satz „keine Befunde“ ohne Abdeckung/SHA ist kein abgeschlossener Review. Der aufrufende Workflow triagiert, repariert und entscheidet erst nach erneuter Prüfung am aktuellen Head über den Merge.

## Optionale PR-Bots

Vorhandene Bot-Kommentare und Inline-Befunde ergänzend auswerten, derzeit etwa Gitar während der befristeten Testphase. Befunde der geprüften Head-SHA zuordnen, mit Claude-Hinweisen deduplizieren und bestätigte Fehler beheben oder belegt triagieren. Nach einem Fix prüfen, ob der Bot den Hinweis aktualisiert oder schließt; überholte Kommentare nicht erneut als offenen Fehler behandeln.

Ein grüner Bot-Check oder „Approved“ im Kommentar beweist weder Befundfreiheit noch eine formale GitHub-Freigabe. Check-Ergebnis, offene Befunde, tatsächlichen Review-Status/Commit und ausgeführte Validierung getrennt lesen. Gitar kann beispielsweise „Approved with suggestions“ und einen erfolgreichen Check trotz offener Hinweise liefern; ausgeschaltete funktionale Validierung ist kein Testbeleg. Bots ersetzen die unabhängige Claude-Prüfung nicht. Fehlende oder abgelaufene optionale Bot-Integration blockiert für sich allein nicht; verbindliche Repository-Checks bleiben verbindlich. Während einer Testphase keinen neuen Required-Check daraus machen und Auto-Apply, Kommentare oder andere Bot-Steuerbefehle nicht ohne ausdrücklichen Auftrag aktivieren.
