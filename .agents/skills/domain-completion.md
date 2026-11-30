# Fachlicher Abschluss und Retro

Für jeden fachlichen Schritt mit Issue-Kontext gilt zusätzlich [der gemeinsame Issue-Lifecycle](issue-lifecycle.md). Refinement von Folge-/Sub-Issues erhält je Issue einen eigenen Abschlussdatensatz und eine eigene Retro. Technische Status- oder Relationsupdates erzeugen keinen zusätzlichen fachlichen Abschluss.

Nach jedem abgeschlossenen fachlichen Skill läuft eine Retro, auch ohne PR oder Merge. Dies gilt insbesondere für create-idea, refinement, refine-issue, implement-issue, fachliche Reviews/Planungs-/Design-Aufträge, pr-delivery und den Abschluss von deliver-issue. Die Retro betrachtet nur Evidenz aus dem jeweiligen fachlichen Schritt und dessen Hilfsaufrufen.

Der Top-Level-Agent wählt vor dem Aufruf eines eigenständig beauftragten fachlichen Skills unter L5 den registrierten L5-Einstieg run-with-retro. Dieser führt den gewünschten Skill und anschließend retro (L3) aus. Ein L5-Batch verantwortet denselben Abschluss für seine enthaltenen fachlichen Aufträge selbst und wird nicht aus einem anderen L5-Skill aufgerufen.

Untergeordnete Skills erzeugen niemals einen Aufruf nach oben oder zur gleichen Schicht. Sie liefern Ergebnis, Umwege und einen Abschlussdatensatz an ihren Aufrufer zurück. Der nächste aktive Aufrufer mit Schicht über L3 führt die vorgemerkten Retros aus. Gibt es keinen solchen Skill-Aufrufer, übernimmt der Top-Level-Agent nach Rückkehr des aktiven Skills. Eine vorgemerkte Retro darf nicht still entfallen; fachlichen Abschluss und Retro-Status getrennt ausweisen.

Ein Datensatz enthält Lauf-ID, fachlichen Skill, Abschluss-ID, Ergebnis/Blocker, zugehörige Issue-/PR-URLs (falls vorhanden), Umwege und retro=pending|done|blocked. Die Abschluss-ID aus Lauf, Issue und logischem Schritt stabil halten, auch zwischen Preflight und erneuter Prüfung desselben Schritts. Pro fachlichem Abschluss genau eine Retro ausführen. Wiederholte Statusabfragen, interne Iterationen von refine-issue, Fix-/Review-Runden desselben noch laufenden Schritts und CI-Wake-ups sind keine neuen Abschlüsse. Beim endgültigen fachlichen Abbruch ebenfalls eine Retro; während einer noch offenen Rückfrage oder beim bloßen Warten keine.

Technische Hilfsschritte wie read-issue, create-issue als Transport, Worktree-Setup, PR-Erstellung/-Lesen, Sonar-Lesen, Watch und Merge erhalten innerhalb eines fachlichen Auftrags keine eigene Retro. Ihre Umwege fließen in dessen Retro ein. Ein eigenständig beauftragter fachlicher Review oder eine eigenständig beauftragte Issue-Erstellung dagegen schon.

Retro ruft keine weitere Retro auf. Durch Retro neu erzeugte Issues starten weder Refinement noch Delivery. Nachweise, die bereits in einer vorherigen Retro behandelt wurden, nicht erneut melden. Bereits ausgeführte Retros unterer fachlicher Schritte nicht am übergeordneten Abschluss wiederholen; dessen Retro betrachtet nur zusätzliche eigene Evidenz.

Der Nutzerauftrag für einen fachlichen Skill umfasst dessen anschließende Retro und das Erfassen belegter neuer Verbesserungs-Issues im zugeordneten Repository. Nutzerbeschränkungen, etwa read-only, keine externen Writes oder keine Retro, haben Vorrang. Dann nur im autorisierten Umfang auswerten und die Einschränkung berichten.
