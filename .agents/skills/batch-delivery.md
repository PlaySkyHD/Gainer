# Gemeinsamer Batch-Vertrag

Gilt für deliver-issues und deliver-retro-issues. Dies ist eine Referenz, kein Skill-Aufruf.

Eingabe: Repository, explizite Issue-Liste oder Filter mit endlichem Snapshot, optional Obergrenze und `--mode hybrid|agentic`. Standard ist hybrid. Auswahl und Modus vor Start festhalten, neue Issues nie automatisch aufnehmen. Ein Issue bedeutet einen vollständigen deliver-issue-Lauf mit eigener Retro.

Beide Modi verlangen vor Implementierung ein vollständiges Refinement: Problem und Belege, Scope, überprüfbare Akzeptanzkriterien, Abhängigkeiten, Prüfplan und geklärte bisher bekannte fachliche Entscheidungen. Ein leeres oder widersprüchliches Issue wird nicht automatisch implementiert. Reine technische Implementierungsentscheidungen gehören zum Agent-Auftrag.

- **hybrid:** Refinement zu Beginn abschließen; fehlende fachliche Angaben gezielt klären. Neue wesentliche Fragen dürfen später aufkommen und werden dem Nutzer gestellt. Abhängige Umsetzung wartet auf die Antwort, unabhängige Untersuchung/Issues können weiterlaufen.
- **agentic:** Der Nutzer übergibt bereits vollständig refinede Issues ohne offene Fragen. Read/Refine validieren diese Voraussetzung; sie erteilen keine Erlaubnis, fehlende Produktentscheidungen zu erfinden. Neue materielle Fragen, Zielkonflikte oder fehlende Befugnisse führen zu `blocked-needs-refinement` mit konkreter Frage/Evidenz und Wiederaufnahmepunkt, ohne interaktive Antwortschleife. Keine stillen Annahmen über Produktverhalten. Unabhängige Issues können weiterlaufen.

Prüfe für die eingefrorene Auswahl zuerst Read/Refinement. Nicht bereite Issues mit Grund ausweisen, nur bereite liefern; nach vorherigen Merges im einzelnen Delivery-Lauf erneut gegen den aktuellen Stand prüfen. Den Modus unverändert an jeden untergeordneten Skill und delegierten Auftrag weitergeben und im Laufdatensatz speichern. Ein Moduswechsel benötigt eine Nutzeranweisung.

Standardmäßig seriell liefern; Parallelisierung nur bei entsprechendem Auftrag, eigener Worktree-Isolation und getrennten Dateibereichen. Abhängigkeiten topologisch einordnen; Blockaden nicht durch blinde Retries umgehen. Merge und Retro getrennt nachhalten, damit nach einem Merge nur die fehlende Retro nachgeholt wird.

Nach jedem abgeschlossenen fachlichen Schritt gilt zusätzlich [der Abschlussvertrag](domain-completion.md). L5-Batches führen insbesondere nach eigenständigem Preflight-Refinement die L3-Retro aus und übergeben dessen Abschluss-ID an deliver-issue. Bereits vom L4-Lauf erledigte Retros nicht wiederholen. Technische Statusabfragen und interne Wiederholungen eines noch offenen fachlichen Schritts erzeugen keine weitere Retro.
