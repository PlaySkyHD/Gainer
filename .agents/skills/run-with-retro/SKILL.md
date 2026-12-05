---
name: run-with-retro
description: Führe einen fachlichen Skill einer tieferen Schicht aus und schließe ihn mit einer Retro ab. Gemeinsamer Einstieg für eigenständige Ideenaufnahme, Refinement, Umsetzung, Planung und Reviews.
metadata:
  layer: "5"
  direct_skills: ["animate", "animation-vocabulary", "apple-design", "audit-animations", "babysit-pr", "code-review", "codebase-design", "complete-parent-issue", "council", "create-idea", "create-issue", "deliver-issue", "emil-design-eng", "find-animation-opportunities", "full-send", "full-stop", "gainer-review", "graphify", "implement-animation-plan", "implement-issue", "improve-animations", "openspec-apply-change", "openspec-archive-change", "openspec-continue-change", "openspec-explore", "openspec-ff-change", "openspec-new-change", "openspec-onboard", "openspec-propose", "openspec-sync-specs", "openspec-update-change", "openspec-verify-change", "pr-delivery", "refine-issue", "refinement", "retro", "review-animations", "set-issue-status", "sol-loop", "tdd"]
  direct_scripts: []
---

# Run With Retro

Für eigenständige fachliche L1-Aufträge mit Issue-Kontext vor tatsächlicher Umsetzung In progress über [set-issue-status](../set-issue-status/SKILL.md) setzen/verifizieren; weitere vom Ziel gelieferte notwendige Übergänge nach Rückkehr übernehmen. [Issue-Lifecycle](../issue-lifecycle.md) beachten: technische/lesende Schritte verändern nichts, reine Planung/Review schließt kein Issue. Bereits vom Ziel verifizierte Übergänge wiederverwenden.

Lies [die Architektur](../architecture.md) und den [fachlichen Abschlussvertrag](../domain-completion.md). Eingabe: beauftragter fachlicher Skill unter L5, dessen Eingaben und geerbter Modus. Der Top-Level-Agent verwendet diesen Einstieg auch, wenn der Nutzer direkt einen fachlichen Skill nennt; keine zusätzliche Bestätigung für die bereits beauftragte Retro verlangen.

Repository-Einstieg: Vor dem fachlichen Auftrag die vorhandenen Repository-Einstiegsdateien prüfen. Neben automatisch geladenen Anweisungen die vorhandene `CLAUDE.md` lesen; eine fehlende `AGENTS.md` ersetzt diese Prüfung nicht. Nur existierende Dateien laden und bereits gelesene oder automatisch geladene Fassungen wiederverwenden; keine zusätzliche Root-Datei und keine Regelkopie anlegen.

1. Prüfe, dass der Zielskill in layers.json als erlaubter Aufruf dieses Einstiegs deklariert ist. Originalauftrag, Modus und Grenzen unverändert weitergeben. Bei einem L5-Ziel übernimmt der Top-Level-Agent dessen eigenen Ablauf; keine L5-Kante erzeugen.
2. Rufe den Zielskill über den Skill-Mechanismus der Laufzeit mit dem Originalauftrag auf. Nur SKILL.md zu lesen und die Schritte nachzubauen ersetzt den Aufruf nicht. Soll refinement eine rohe Idee bearbeiten, rufe auf dieselbe Weise zuerst create-idea auf, danach dessen Retro und anschließend refinement mit der bestätigten Issue-URL. Dadurch liegt die Ideen-Retro vor dem nächsten fachlichen Schritt. Sammle fachliche Abschlussdatensätze des Ziels und gegebenenfalls enthaltener fachlicher Schritte. Technische Hilfsaufrufe nicht als zusätzliche fachliche Abschlüsse behandeln.
3. Nach Rückkehr für jeden noch offenen fachlichen Abschluss [retro](../retro/SKILL.md) ausführen, mit dessen konkreter Evidenz und Umwegen. Kein PR ist erforderlich. Wurde eine Retro bereits vom Zielworkflow ausgeführt, deren Abschluss-ID übernehmen und nicht wiederholen. Die Retro des übergeordneten Abschlusses enthält nur zusätzliche Evidenz.
4. Bei endgültigem fachlichen Abbruch ebenfalls Retro ausführen. Bei CI-Warten oder einer noch zu beantwortenden Hybrid-Frage den Zustand speichern und später fortsetzen. Agentic-Blockaden mit dem Klärungsbedarf zurückgeben; die Retro erfindet keine Produktentscheidung.
5. Ergebnis des Zielskills und Retro-Status/Issue-URLs gemeinsam berichten. Fehlende Retro-Rechte oder API-Probleme als eigenen Blocker ausweisen, ohne einen erfolgreichen fachlichen Schritt zurückzunehmen.

Die zulässigen Zielskills stehen vollständig im Manifest; sie werden erst bei tatsächlicher Auswahl geladen. Dieser Skill erzeugt selbst keinen zusätzlichen fachlichen Abschluss und damit keine weitere Retro über die bereits erfassten Zielabschlüsse hinaus.
