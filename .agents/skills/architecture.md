# Skill-Architektur

Quelle für Skills ist `.agents/skills`; `.claude/skills` enthält nur relative Symlinks. Ordner bleiben flach, damit beide Agents sie entdecken. Schicht und direkte Aufrufe stehen im Frontmatter jedes Skills; [layers.json](layers.json) ist die daraus generierte Sicht.

## Direkte Aufrufmetadaten

```yaml
metadata:
  layer: "4"
  direct_skills: ["read-issue", "refine-issue"]
  direct_scripts: []
```

`direct_skills` nennt ausschließlich mögliche direkte Skill-Aufrufe, einschließlich bedingter Wege und Fallbacks. `direct_scripts` nennt ausschließlich direkt angeordnete Repository-Skripte als Repository-relative Einstiegspfade ohne Argumente, etwa `scripts/pr_wait.py`. Ruft A den Skill B auf und B ein Skript, gehört das Skript nur zu B. Von einem Skript importierte Hilfsmodule, reine Dokumentverweise, externe CLI-Tools und unverbindliche Empfehlungen sind keine direkten Kanten. Beide Listen sind immer vorhanden, auch leer. Die Einträge sind JSON-kompatible YAML-Flow-Listen (doppelt zitierte Strings, keine Kommentare innerhalb der Liste); die Standardbibliothek liest dieses begrenzte Format ohne zusätzliche Dependency. Mehrzeilige Flow-Listen sind ebenfalls möglich.

Metadaten sind die Quelle. Nach Änderungen `python3 scripts/check_skill_layers.py --write-registry` ausführen; das aktualisiert layers.json und die [interaktive HTML-Ansicht](../../docs/skill-graph.html) gemeinsam. Normale Validierung und Exporte schreiben keine Dateien und prüfen beide generierten Dateien auf Drift, auch nach Änderungen der HTML-Vorlage `scripts/skill_graph.html`. Die CLI arbeitet ausschließlich im Repository ihrer eigenen Skriptdatei, unabhängig vom aktuellen Arbeitsverzeichnis; kein frei übergebenes Zielverzeichnis. Unbekannte oder schichtwidrige Skill-Ziele, doppelte Einträge, fehlende/ausbrechende Skriptpfade und Drift sind Fehler. Deklarationen beschreiben mögliche Aufrufe, keine bereits erfolgten Laufzeitaufrufe und keine automatische Vollständigkeitsgarantie für Fließtext.

Deterministische Exporte aus denselben validierten Metadaten:

```bash
python3 scripts/check_skill_layers.py --format json > /tmp/skill-graph.json
python3 scripts/check_skill_layers.py --format mermaid > /tmp/skill-graph.mmd
python3 scripts/check_skill_layers.py --format html > /tmp/skill-graph.html
```

JSON enthält typisierte Skill-/Skriptknoten mit stabilen IDs (`skill:<name>` und `script:<pfad>`) und direkte Kanten; Mermaid gruppiert Skills nach Schichten und Skripte separat. Die Ausgabe ist sortiert und ohne Zeitstempel. Transitive Kanten werden nicht ergänzt. Die normale CI-Prüfung validiert dieselbe Quelle und den generierten Manifeststand.

Die selbstständige HTML kann lokal ohne Server, Netzwerk oder zusätzliche Bibliothek geöffnet werden. Sie zeigt L5 bis L1 von oben nach unten, gerichtete direkte Skill-Kanten und Suche/Hover/Klick/Tastatur-Fokus. Skripte stehen im Tooltip und einer separaten Box ohne Layer. Die Skill-CI validiert den Snapshot und exportiert bei jedem main-PR/main-Push das Download-Artefakt `skill-graph`. Die Ansicht ist versionierter Build-Output, nicht von Hand bearbeiten; Aktualisierung erfolgt durch denselben Generator wie das Manifest, ohne Bot-Commits auf main.

## Abhängigkeitsregel

Ein Skill auf Ln darf nur registrierte Skills auf Lm mit m < n aufrufen. L1 ruft keine Skills auf. Keine Geschwisteraufrufe, Rücksprünge oder Zyklen. Das gilt auch für indirekte Aufrufe, Unteragenten, automatische Skill-Auswahl und das Laden eines anderen SKILL.md als Verhaltensanweisung. CLI, Tools, Skripte und eigene Referenzdateien sind keine Skills. Ein unverbindlicher Hinweis, welchen Skill der Nutzer später starten kann, ist kein Aufruf.

Vor dem Aufruf den Eintrag in layers.json prüfen. Nicht deklarierte Aufrufe sind verboten. Ein unbekannter/externer Skill muss vor der Integration auf Abhängigkeiten geprüft und mit Schicht registriert werden; kein blinder Aufruf aus dynamischen CLI-Instructions. Bei unerlaubter Abhängigkeit die Verantwortung korrekt verschieben, nicht den Aufruf als Inline-Arbeit tarnen. Direkte Nutzung durch den Nutzer ist auf jeder Schicht möglich.

- L1: spezialisierte Fähigkeiten, etwa Issue lesen/erstellen, Worktree, Review, OpenSpec-Artefakte/Apply/Verify und Design-Referenzen.
- L2: zusammengesetzte Verfahren, etwa Refinement, Implementierung, OpenSpec-Archiv/Sync und TDD.
- L3: Abschluss und Rückkopplung, etwa PR-Delivery, Retro und OpenSpec-Onboarding.
- Ideen und Refinement: create-idea (L2) erfasst frühe Ideen über create-issue (L1); refinement (L3) führt Ideen oder Issues über refine-issue (L2) bis zum umsetzungsreifen Auftrag. Offene Fragen sind bei einer Idee erlaubt, beim Status ready nicht.
- L4: ein Issue vollständig liefern.
- L5: mehrere Issue-Lieferungen koordinieren.
- L5-Einstiege: deliver-issues für eine allgemeine Auswahl und deliver-retro-issues für agent-retro. Beide verwenden [hybrid/agentic](batch-delivery.md); beide Modi starten mit vollständig veröffentlichtem Refinement ohne offene materielle Fragen. Erst nach bereitem Start auftretende Fragen klärt hybrid interaktiv; agentic blockiert ohne interaktive Umsetzungsschleife.

Die bestehenden Design- und OpenSpec-Skills behalten ihre fachliche Rolle. Querverweise zur Einordnung oder zum nächsten Nutzerauftrag sind keine Laufzeit-Abhängigkeiten. Die tatsächlich genutzten Aufrufe sind im Manifest erfasst. Batch-Orchestrierung liegt ausschließlich in deliver-issues und dem spezialisierten Retro-Einstieg.

Graphify ist als L2-Werkzeugworkflow zentral registriert. Animationsaufgaben sind in audit-animations (L1), improve-animations (L2, ausschließlich Audit-Koordination) und implement-animation-plan (L3, ausgewählte Umsetzung) getrennt. TDD (L2) verwendet vorhandenes Refinement statt einer zusätzlichen Pflichtbestätigung für jede Testgrenze und beachtet hybrid/agentic.

PR-Skills aus tstack für Arbeit außerhalb der Issue-Delivery: file-pr (L2) stellt einen knappen PR, babysit-pr (L2) begleitet ihn durch CI, Sonar und Konflikte, full-send (L3) liefert bis zum Merge, full-stop (L4) bis zur Merge-Bereitschaft. sol-loop und council (L1) holen Reviews anderer Anbieter; sie ergänzen code-review und ersetzen es nicht. Issue-Delivery bleibt bei deliver-issue und pr-delivery. Alle PR-Wege prüfen den aktuellen Head mit `python3 scripts/pr_wait.py <pr> --once`, bevor sie einen PR als bereit melden.

## Workflow-Auswahl

Den Workflow nach dem ursprünglichen Arbeitsziel wählen, nicht nach dem letzten technischen Schritt. Ein erwähnter PR verengt einen Implementierungsauftrag nicht auf PR-Filing. Ein ausdrücklich ausgelöstes full-send oder full-stop hat Vorrang und setzt die Änderung auf dem tstack-Weg außerhalb der Issue-Delivery um. Die Auswahl erteilt keine zusätzlichen Push-, Merge- oder Deployment-Rechte; engere Nutzergrenzen bleiben erhalten.

- Implementierung im Repository mit späterem PR, mit vorhandenem oder neu anzulegendem Issue: vor Code über deliver-issue. Issue und Refinement entstehen vorher im zuständigen Ablauf (create-idea, refinement); ein unvorbereitetes Issue wird nicht direkt implementiert.
- Ausdrücklich eigenständiger PR für einen bereits vorbereiteten Branch: file-pr, mit Pflicht-Issue-Verknüpfung. Ruft full-send file-pr als eigenen Filing-Schritt auf, gilt das ebenfalls als eigenständiges Filing.
- Offener PR während autorisierter vollständiger Issue-Delivery: der Auftrag endet nicht mit dem PR. pr-delivery führt den bestehenden PR weiter oder speichert einen belegten Warte- oder Blockadezustand; kein zweiter PR und kein neuer Worktree für bereits erledigte Schritte.

## Übergaben und Wiederaufnahme

Vor Issue-Delivery gilt der gemeinsame [Design-/Readiness-Vertrag](refinement-readiness.md): Refinement veröffentlicht eine ohne alten Chat umsetzbare Lösung, Delivery validiert sie in beiden Modi und blockiert fehlende materielle Planung. Ein Todo-Status allein ersetzt diese Prüfung nicht.

Alle Skills beachten [den gemeinsamen Issue-Lifecycle](issue-lifecycle.md). Fachliche Fortschritte pflegen native Preview-Statuses über set-issue-status (L1); L1 liefert nötige Übergänge an den höheren Aufrufer. deliver-issue verwendet zusätzlich claim-issue (L1) zur Besitzprüfung/Selbstzuweisung. Native Abhängigkeiten und Parent/Sub-Issues pflegt link-issue-relations (L1). Lesende Hilfsschritte erhalten den Status; kein Fortschritt auf Kosten fremder laufender Arbeit.

complete-parent-issue (L2) prüft nach erledigten Kindern den gesamten Parent-Scope über die bestehenden L1-Adapter und schließt nur bei vollständiger Erfüllung. PR-Delivery und die bereits-erledigt-Wege der Delivery-Einstiege binden ihn ein. Geschlossene Kinder allein lösen keine automatische Schließung aus; Vorfahren werden begrenzt und einzeln geprüft, ohne zusätzliche GitHub Action oder neue Implementierung.

code-review (L1) führt das unabhängige Claude-Review für Implementierungs- und PR-Workflows aus; gainer-review (L1) liefert ergänzende Projektregeln. Das Laden der Regeln allein ist keine unabhängige Review-Ausführung. Der aktuelle Reviewer/Head und die Abdeckung müssen nachgewiesen werden.

Die tatsächlich bedingten Aufrufe für Graph-Navigation und Motion-Arbeit stehen in [specialist-routing.md](specialist-routing.md). Sie sind Teil von Refinement, Implementierung und PR-Abschluss; das Manifest allein bedeutet noch keinen ausgeführten Spezialaufruf. Pro Lauf die Auswahl mit Scope und Belegen ausweisen.

Nach eigenständig beauftragten fachlichen Skills gilt [der Abschlussvertrag mit Retro](domain-completion.md). Der Top-Level-Agent verwendet dafür run-with-retro (L5); niedrigere Skills geben Abschlussdatensätze zurück und rufen niemals die L3-Retro nach oben oder zur Seite auf. Eine fertige Idee wird als GitHub-Issue gespeichert und empfiehlt Refinement. Erfolgreiches Refinement empfiehlt passende Issue-Delivery in einer neuen Session; nur empfehlen und Übergabe liefern, keine neue Session automatisch starten. Das betrifft nur Refinement-Übergaben; Sessions pro Issue innerhalb eines beauftragten Batches regelt deliver-issues.

Alle aufgerufenen Skills beachten den geerbten Modus gemäß [Batch-Vertrag](batch-delivery.md), auch wenn ein älterer Einzel-Skill bei fehlenden Angaben allgemein eine Rückfrage empfiehlt. Agentic gibt materielle Fragen als `blocked-needs-refinement` zurück; hybrid kann sie interaktiv klären. Ein Hook darf die Abhängigkeitsrichtung nicht durch einen automatischen Aufruf nach oben umgehen.

Untere Skills kehren zum Aufrufer zurück. Dessen ursprünglicher Nutzerauftrag bleibt erhalten. Ein Proposal-Aufruf bearbeitet nur Planung; ein bereits beauftragter Delivery-Lauf führt anschließend die Implementierung aus. Keine neue Bestätigung für bereits autorisierte Schritte. Bei direkten Einzelaufrufen bleibt deren enger Scope erhalten.

Führe pro Issue einen kleinen Laufdatensatz: Repository/Issue-URL, Issue-Änderungszeit, Phase/Status, Worktree/Branch, origin/main-Basis-SHA, Change/Archivpfad, PR-URL, aktueller Head-SHA, Review-Abdeckung/Befunde, Check- und Sonar-Belege mit SHA, Merge-SHA, Umwege, Retro-URLs, nächster Schritt und Blocker. Speichere ihn bei Warten oder Übergabe als lokale Datei im Git-Common-Dir unter `agent-delivery/<issue>.json` (absoluten Pfad über `git rev-parse --path-format=absolute --git-common-dir` bestimmen), nicht im Produkt-Diff. Keine Tokens oder privaten Inhalte speichern.

Zustände: `read → prepared → refined → implemented → reviewed → pr-open → waiting/fixing → green → merged → retro-done → delivered`; alternativ `needs-input`, `blocked`, `already-done`. Belege gelten ausschließlich für ihren Head-SHA. Vor Wiederaufnahme Zustand und Remote prüfen, keine doppelten PRs, Issues, Worktrees oder Merges. Bei einem wiederholt identischen Fehler ohne neue Diagnose oder einer externen Sperre Ursache und benötigte Eingabe berichten. Keine grüne Behauptung ohne Beleg.

Skill-Aufruf allein erteilt keine pauschalen Rechte für andere Projekte, Live-Deployments oder Nachrichten. Der explizite Delivery-Auftrag umfasst den beschriebenen PR/Merge und belegte Retro-Issues, sofern der Nutzer ihn nicht einschränkt. TestFlight/Deployment ist ein gesonderter Auftrag.

## Pflege und Prüfung

Neue/angepasste Skills mit layer, direct_skills und direct_scripts im Frontmatter pflegen, Claude-Symlink anlegen und layers.json über `python3 scripts/check_skill_layers.py --write-registry` regenerieren. Prüfen mit `python3 scripts/check_skill_layers.py`; Verhaltensprüfungen der Helfer mit `python3 -m unittest discover -s tests/skills -p 'test_*.py'`. Die CI führt beides aus. Die statische Prüfung erkennt deklarierte Kanten und lokale SKILL.md-Links, kann jedoch frei formulierte oder dynamisch erfundene Aufrufe nicht technisch zur Laufzeit verhindern.
