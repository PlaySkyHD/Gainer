---
name: implement-issue
description: "Setze ein vorbereitetes Issue im isolierten Worktree um: zuerst OpenSpec-Proposal und Tasks, dann Implementierung, Prüfungen und Code-Review."
metadata:
  layer: "2"
  direct_skills: ["animate", "code-review", "gainer-review", "openspec-apply-change", "openspec-propose", "openspec-verify-change", "review-animations", "set-issue-status"]
  direct_scripts: []
---

# Implement Issue

Auch bei direktem Aufruf vor Umsetzung den veröffentlichten [Design-/Readiness-Nachweis](../refinement-readiness.md) validieren. Ein bloßes `ready` oder Todo genügt nicht. Fehlende materielle Planung ergibt in beiden Modi `blocked-needs-refinement`; keine Implementierung und kein Proposal zum Nachholen dieser Planung. Das nachfolgende OpenSpec-Proposal übernimmt das bereits geklärte Design und konkretisiert dessen Tasks.

Bei Issue-Kontext vor tatsächlicher Umsetzung über [set-issue-status](../set-issue-status/SKILL.md) In progress setzen/verifizieren; fremde Zuständigkeit blockiert. Vorhandenen Delivery-Besitzbeleg übernehmen, eigenständig keine automatische Selbstzuweisung. [Issue-Lifecycle](../issue-lifecycle.md) beachten. Gespeicherten Refinement-/Explore-Kontext verwenden, keinen Explorer aus diesem Implementierungsweg starten.

Übernimm den Modus aus dem Aufrufer. Bei neuen materiellen Fragen in agentic `blocked-needs-refinement` mit Evidenz zurückgeben, ohne zu raten oder den Nutzer interaktiv abzuwarten. In hybrid gezielt klären und abhängige Arbeit bis zur Antwort anhalten. Vererbe diese Regel auch an OpenSpec-Aufrufe.

Lies [die Architektur](../architecture.md). Eingabe: refinierter Auftrag (`ready`), Worktree/Branch/Basis und optional vorhandener Change.

1. Prüfe Arbeitsverzeichnis und fremde Änderungen. Erzeuge vor Produktcode einen thematisch passenden Change mit [openspec-propose](../openspec-propose/SKILL.md); verwende vorhandene fachliche Capabilities. Der Change gilt ausnahmslos, auch für Betriebsthemen (Capability `operations`); Regel: Abschnitt „OpenSpec“ in [code-review.instructions.md](../../instructions/code-review.instructions.md). Vor dem ersten `openspec`-Befehl die dort genannte gepinnte CLI unter `tools/openspec/` installieren und über ihren Pfad aufrufen; Reviewer-Briefs nennen denselben Pfad. Ein bereits passender aktiver Change wird weiterverwendet. Der Proposal-Aufruf endet mit Artefakten und kehrt hierher zurück; der explizite Implementierungsauftrag erlaubt danach die nächste Phase.
2. Prüfe Scope und `openspec validate <change> --strict`. Die Change-Validierung prüft die Länge von MODIFIED-Anforderungen nicht. Den Anforderungstext (ohne Szenarien) unter 500 Zeichen halten; eine neue Pflicht als eigene ADDED-Anforderung anlegen, statt eine bestehende zu verlängern. Bei wesentlichen offenen Produktentscheidungen nicht raten.
3. Implementiere mit [openspec-apply-change](../openspec-apply-change/SKILL.md). Wenn akzeptierte Tasks Animationen oder Gestenbewegung ändern, diese Tasks unter diesem L2-Aufrufer gezielt mit [animate](../animate/SKILL.md) ausführen; Apply und Animate rufen einander nicht auf und bearbeiten nicht gleichzeitig dieselben Dateien. Vorhandene Motion-Pläne/Audit-Belege übernehmen. Nutze Backend-/Mobile-/Security-Instructions. Bei Bugs Ursache belegen, bei Werten von außerhalb der Schicht (Server, Scanner, Sync, nativer Code) auch die Quelle prüfen, und einen sinnvollen Regressionstest mit beobachtetem Rot vor dem Fix und Grün danach liefern. Keine fremden Änderungen zurücksetzen.
4. Führe die passenden Format-, Analyzer- und Bereichstests aus. Eine neue Worktree-Installation benötigt etwa `flutter pub get`. Keine vollständigen langen Suiten ohne konkreten Bedarf. Jede Task-Checkbox erst bei nachgewiesenem Ergebnis setzen. Ausnahme: Swift-Builds, macOS-/XCTest-Läufe und Workflow-Änderungen belegt erst die PR-CI. Dafür keine eigene Task-Checkbox anlegen. Den CI-Job als Prüfung in der umsetzenden Task nennen und die Task nach lokaler Umsetzung abhaken. pr-delivery prüft den CI-Beleg am Head. Erzwingt ein CI-Fehler eine Planungsänderung, gilt die Rücknahmeregel unten.
5. [openspec-verify-change](../openspec-verify-change/SKILL.md) gleicht Code und Artefakte ab. Prüfe den vollständigen Diff gegen die Remote-Basis mit [gainer-review](../gainer-review/SKILL.md). Für tatsächliche Motion-Änderungen zusätzlich [review-animations](../review-animations/SKILL.md) auf den betroffenen Diff anwenden. Übersehene/abgeschnittene Dateien ausdrücklich nachprüfen. Korrigiere belegte Fehler im Scope und wiederhole betroffene Checks; begründet verworfene Hinweise festhalten.

Die Auswahlbedingungen stehen in [specialist-routing.md](../specialist-routing.md). Verwendete Spezialskills und begründete Nichtbetroffenheit ausweisen. Keine zweite Implementierung über einen höheren Plan-Skill starten.

Nach vollständigen Tasks und Abgleich, vor dem Review vor dem Push: die Umsetzung samt aktivem Change als Conventional Commit festhalten, dann den Change mit der gepinnten CLI über `openspec archive <change> -y` samt Sync in die Hauptspecs archivieren, `openspec validate --specs --strict` ausführen und das Archiv als eigenen Commit `docs(openspec): archive <change>` festhalten. Scheitert die Validierung, die noch nicht committete Archivierung mit `git restore --staged --worktree openspec` und `git clean -fd openspec/specs openspec/changes/archive` verwerfen, den Delta korrigieren und erneut archivieren. Verlangt eine Nacharbeit (Review-Befund, Änderungswunsch) Änderungen an Proposal, Design, Spec-Deltas oder Tasks, den Archiv-Commit per `git revert` zurücknehmen, den aktiven Change unter `openspec/changes/<name>/` ändern, umsetzen und vor dem nächsten Review erneut archivieren und validieren; keinen zweiten Change anlegen. Reine Codekorrekturen innerhalb bestehender Tasks lassen Archiv und Hauptspecs unverändert.

Danach den vollständigen lokalen Diff vor dem Push zusätzlich über [code-review](../code-review/SKILL.md) unabhängig durch Claude prüfen lassen. gainer-review beschreibt die Gainer-Regeln; es ist kein Ersatz für diese unabhängige Prüfung. Befunde beheben oder belegt triagieren und nach Änderungen den relevanten Stand erneut prüfen lassen.

Liefere Archivpfad und Archiv-Commit, Implementierungsstand, Prüfbelege, Review-Abdeckung/Befunde und Umwege. Noch kein Merge.

