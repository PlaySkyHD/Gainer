# Gemeinsamer Issue-Lifecycle

Alle Skills mit Issue-Kontext beachten GitHubs native Issue-Statuses (Public Preview), unabhängig von Labels, dem binären state und Projects-Feldern. [API und Übergänge](https://docs.github.com/en/issues/tracking-your-work-with-issues/learning-about-issues/about-issue-statuses). Explizites read-only hat Vorrang.

| Fachlicher Schritt | Statuspflege |
| --- | --- |
| Neue Idee, neues Produkt-/Retro-/Folge-Issue | Backlog. Vorhandene Duplikate nicht zurückstufen. |
| Refinement | Backlog bei offenen Fragen erhalten; nach vollständig gespeichertem Refinement Todo. Laufende Implementierung/Review nicht zurückstufen. Reine Readiness-Prüfung verändert nichts. Belegtes already-done: Beleg kommentieren und schließen (completed oder not planned), nicht in Backlog lassen. |
| Tatsächliche Implementierung | In progress. Delivery übernimmt zusätzlich Selbstzuweisung; eigenständige Umsetzung prüft Besitz, weist aber nicht automatisch zu. |
| Offener, bereiter PR | In review. Draft bleibt In progress. Rückstufung nur, wenn kein anderer bereiter PR verknüpft ist. |
| Gemergt, sämtliche Akzeptanzkriterien erfüllt | Done und geschlossen als completed nachprüfen; manuelle schließende Development-Verknüpfung verwenden. Kein Done nur wegen abgeschlossener Planung/Review oder eines einzelnen Sub-Issues. Ein **Nachweis nach Merge** folgt nach der Schließung; Fehlschlag regelt pr-delivery Schritt 9. |
| Lesen, Audit, Planung, technische Helfer, CI-Warten | Status erhalten. Kein eigener Fortschrittsübergang. |
| Blockade/Abbruch | Letzten belegten Status erhalten und Blocker im Laufdatensatz ausweisen. Kein erfundener Blocked-Status, kein Done und kein automatisches Freigeben fremder Arbeit. |

L2+ verwendet für notwendige Übergänge den deklarierten set-issue-status. L1 liefert nötige Übergänge als Ergebnis an seinen höheren Aufrufer; bei eigenständigen fachlichen L1-Aufträgen übernimmt run-with-retro. Technische Hilfsschritte schreiben nicht zusätzlich denselben Übergang. Ohne Issue-Kontext kein Issue eigens dafür erzeugen. Statuspflege ist Teil des fachlichen Schreibauftrags, kein Anlass für erneute Erlaubnisfragen.

Vor Umsetzung/Wiederaufnahme Assignees, Status, aktive PRs und Laufdatensatz frisch prüfen. Fremde Assignees oder andere laufende Arbeit ergeben blocked-owned. Gleicher Login allein beweist keine eigene Session. Hybrid kann eine ausdrückliche Übergabe klären; agentic blockiert. Fremde Zuweisungen und laufende Zustände nicht überschreiben. Fehlende Preview-Unterstützung/Berechtigung ist bei erforderlichem Übergang blocked-status, kein stiller Ersatz durch Labels.

Batch-Einstiege pflegen jeden Issue-Lauf separat, ohne den ganzen Backlog zu reservieren. Sub-Issues besitzen eigene Assignees, Status, Refinement- und Retro-Datensätze. Ein fertiges Kind schließt den Parent nicht automatisch; der Parent braucht seine eigenen erfüllten Kriterien. Nimmt ein Parent mit eigenem Lieferumfang die Kinder ausdrücklich aus seinen Kriterien aus, schließt ihn sein eigener gemergter PR über die schließende Verknüpfung; offene Kinder halten ihn dann nicht offen. Abhängigkeiten über blocked_by/blocking, fachliche Zerlegung über parent/sub_issues abbilden; beide Beziehungen nur bei tatsächlichem Bedarf kombinieren.

Nach bestätigtem Kind-Abschluss den nativen Parent erneut fachlich prüfen. Vollständige Pagination, erledigte Kind-Ergebnisse samt Abschlussgründen und sämtliche eigenen Parent-Kriterien belegen; `100 %` allein genügt nicht. Reine Übersichten ohne Restscope können Done/closed/completed werden, unerfüllte Kriterien oder offene Voraussetzungen halten sie offen. L3+ nutzt dafür den deklarierten L2 complete-parent-issue; niedrigere Skills melden den Kandidaten an ihren höheren Aufrufer. Keine Action schließt Parents allein anhand geschlossener Kinder. Vorfahren nur begrenzt, dedupliziert und je Parent mit frischer Prüfung bearbeiten; beim ersten nicht erfüllten Parent stoppen.
