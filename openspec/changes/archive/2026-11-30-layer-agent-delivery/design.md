# Design

## Kontext

Die tatsächlichen bestehenden Skills wurden auf aktuellem origin/main gefunden; ein älterer Checkout enthielt sie noch nicht. Die Änderung entsteht deshalb in einem isolierten Worktree auf dem aktuellen Remote-Stand.

## Entscheidungen

- Gemeinsamer Issue-Lifecycle statt Statuslogik je technischer Operation. set-issue-status, claim-issue und link-issue-relations liegen auf L1. Fachliche L2+-Aufrufer pflegen Backlog/Todo/In progress/In review/Done; lesende Helfer erhalten den Status. Delivery reserviert lokal, prüft fremde Assignees und aktive Läufe, weist sich selbst zu und verifiziert den Write. Dies ist keine atomare verteilte Sperre.
- Explore läuft ausschließlich im vorgelagerten refinement, sein Kontext wird veröffentlicht. Delivery prüft gespeicherte Bereitschaft und offene native Voraussetzungen, beginnt keinen neuen Explorer. Folge-Issues werden duplikatfrei als begrenzte Refinement-Queue geführt, echte Teilaufgaben als Sub-Issues und Voraussetzungen als blocked_by verknüpft. L3 koordiniert wiederholte L2-Prüfungen ohne rekursive Geschwisteraufrufe; pro Issue eigene Abschlüsse/Retros. Refined und aktuell lieferbar sind getrennte Aussagen.

- create-idea auf L2 erstellt über create-issue auf L1 ein GitHub-Issue mit Refinement-Empfehlung. refinement auf L3 klärt das Issue über refine-issue auf L2. Nach readiness folgt eine Empfehlung für Delivery in einer neuen Session, kein automatischer Start. Die Veröffentlichung des refineden Stands ist Voraussetzung der Übergabe.
- run-with-retro auf L5 führt eigenständig beauftragte fachliche Skills und danach retro auf L3 aus. Untere Skills geben Abschlussdatensätze zurück; sie rufen keine gleichrangige oder höhere Retro auf. Bestehende höhere Delivery-Aufrufer schließen ihre fachlichen Phasen selbst ab. Stabile Abschluss-IDs verhindern doppelte Retros, technische Hilfsschritte werden nicht einzeln ausgewertet.
- Flache Skill-Ordner für automatische Discovery behalten. metadata.layer und layers.json bestimmen Schicht und tatsächliche Abhängigkeiten. Jede Kante muss strikt absteigen; Schichten dürfen übersprungen werden.
- deliver-issues übernimmt die bisherigen Batch-Briefs, Konfliktprüfung, Qualitätsbelege, Watch- und Übergaberegeln. Ein zweiter paralleler Einstieg mit derselben Verantwortung entfällt.
- Graphify einschließlich unveränderter Paketressourcen wird von der Claude-Kopie in die zentrale Quelle verschoben und als L2 registriert. Die Prüfung kontrolliert zusätzlich alle Claude-Quellen/Aliase; reine Manifestprüfung konnte den früheren Sonderfall nicht sehen.
- audit-animations (L1) prüft selbst lesend, improve-animations (L2) koordiniert ausschließlich Audits und implement-animation-plan (L3) übernimmt die explizit ausgewählte Umsetzung mit tieferen OpenSpec-/Motion-/Review-Skills. Audit-Referenzen liegen beim Auditor, keine geteilten Skill-Aufrufe auf derselben Schicht.
- TDD verwendet bereits abgestimmte Kriterien für die Testgrenzen. Nur neue materielle Fragen benötigen hybrid-Klärung beziehungsweise blockieren agentic; explizite Nutzerfreigaben bleiben erhalten. Reviews verwenden den vorhandenen gainer-review-Skill.
- Specialist-Routing erfolgt nach Issue-Scope und tatsächlichem Diff. refinement und deliver-issue können Graphify auf L2 verwenden; refine-issue nutzt einen gezielten L1-Motion-Auditor. implement-issue verwendet animate und review-animations für betroffene Tasks; pr-delivery erneuert Motion-Reviews am aktuellen Head. Nur wenn ein bestätigter Animationsplan den gesamten Scope abdeckt, wählt deliver-issue den separaten L3-Planweg statt der Standardimplementierung. Es gibt genau einen Implementierungsverantwortlichen und einen Archivierungsverantwortlichen; bestehende Worktrees und Belege werden weiterverwendet.
- Bestehende Spezial-Skills mit Schichten versehen, ihre Aufgaben erhalten. Dynamische OpenSpec-Delegation unterliegt derselben Deklaration; Hinweise auf einen späteren Nutzerauftrag sind keine Aufrufe.
- L4 orchestriert eine Lieferung, L5 eine feste Auswahl oder den Abschluss eines eigenständigen fachlichen Auftrags. Die Retro läuft nach den abgeschlossenen fachlichen Schritten und beim endgültigen Abbruch. Neue Retro-Issues werden nie automatisch in denselben Batch aufgenommen.
- Gemeinsamer Batch-/Modusvertrag als Referenz statt gegenseitiger L5-Aufrufe. Standard hybrid; agentic blockiert neue materielle Fragen und erfindet keine Produktentscheidungen.
- PR-/Sonar-Belege an Head-SHA binden. Scanner-Erfolg ersetzt weder Quality-Gate noch Hotspot-Bewertung. PR-Watch nutzt bevorzugt T3-Ereignisse und speichert einen Wiederaufnahmepunkt.
- Worktree-Helfer holt origin/main und startet exakt auf dessen SHA. Nutzer-main und lokale Änderungen werden weder gewechselt noch bereinigt.
- Statische Prüfung kontrolliert registrierte Kanten, explizite Skill-Links, Frontmatter und Symlinks. Sie ist keine Runtime-Sandbox; semantische oder dynamisch erfundene Aufrufe benötigen weiterhin Review.
- REST für Issue-Lesen umgeht den belegten Projects-classic-Fehler. API-Helfer nutzen Pagination und behandeln Ausfälle nicht als Erfolg.

## Risiken und Validierung

Die Backend-Sonar-Analyse erfasst auch Python-Helfer. Derselbe Job führt daher deren Offline-Tests mit gepinnter Coverage.py-Version aus und importiert den Cobertura-Bericht; zusätzlich gilt mindestens 80 Prozent gemessene Python-Quellabdeckung ohne Testdateien. Repository-Pfade werden ausschließlich als cwd übergeben, Branches vor dem ersten Git-Aufruf validiert und Worktree-Operanden hinter -- gesetzt. Die Architekturprüfung bleibt in kleine Prüffunktionen getrennt, ohne Schichten-/Aliasregeln zu entfernen.

Offline-Verhaltenstests decken frische Git-Basis, lokale Änderungen, Fetch-Fehler, Kollisionen, paginierte Kommentare und Sonar-Befunde sowie Architekturverstöße ab. Die Live-Delivery wird bei dieser Skill-Änderung nicht mit einem echten Issue/PR/Merge ausprobiert. GitHub-Berechtigungen, erforderliche Freigaben und Sonar-Analysezuordnung bleiben Bedingungen des späteren konkreten Laufs.
