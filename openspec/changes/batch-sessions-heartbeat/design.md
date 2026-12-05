# Design

## Context

Siehe proposal.md. Der Batch-Vertrag (`batch-delivery.md`) gilt für `deliver-issues` und `deliver-retro-issues`. `architecture.md` verbietet, nach Refinement automatisch eine neue Session zu starten. `deliver-issues` beschreibt nur delegierte Subagents samt T3-Registrierung über den Orchestrator. Die Regel „Umgebungsneutrale Regeln und Skills“ verbietet Host-Pfade und Schritte für nur eine Agent-Umgebung.

## Goals / Non-Goals

**Goals:**
- Fähigkeitsbasierte Regeln: Session pro Issue und Heartbeat greifen, wenn die Laufzeit die Fähigkeit bietet; T3 nur als Beispiel.
- Ein einziger Ort je Regel: Session pro Issue in `deliver-issues`, Heartbeat und Folgerunden in `batch-delivery.md`; `deliver-retro-issues` verweist.

**Non-Goals:**
- Kein Heartbeat- oder Pacer-Skript im Repo, keine konkreten Pacer-Pfade oder Grenzwerte.
- Keine Änderung der Refinement-Übergabe (weiterhin nur Empfehlung, keine automatische Session).

## Decisions

- **Session pro Issue im Skill `deliver-issues`, nicht im Batch-Vertrag:** Der Batch-Vertrag beschreibt Auswahl, Modus und Reservierung; der Ausführungsweg steht bereits in `deliver-issues`. `deliver-retro-issues` verweist auf beide Stellen statt zu kopieren. Alternative: alles in `batch-delivery.md` – verworfen, weil der bestehende Subagent-Absatz in `deliver-issues` steht und als Rückfall daneben bleiben soll.
- **Heartbeat liest den Laufdatensatz unter `<git-common-dir>/agent-delivery/`, nicht den Chat:** der Datensatz übersteht Neustarts und ist umgebungsneutral adressiert.
- **Stillstandsschwelle 20 Minuten bei 30-Minuten-Intervall:** aus dem Issue übernommen; verhindert Anstoßen einer Session, die nur kurz zwischen zwei Schritten ruht.
- **Pacer nur bedingt („sofern konfiguriert“):** Pfade und Grenzwerte bleiben in der lokalen Umgebung.
- **Abgrenzung in `architecture.md`:** ein Halbsatz, dass Batch-Sessions nach `deliver-issues` nicht unter das Refinement-Verbot fallen.

## Risks / Trade-offs

- [Doppelte PRs oder Worktrees beim Anstoßen] → Heartbeat stößt mit Stand an; die Session nutzt den gebundenen Worktree, claim-issue und pr-delivery finden bestehende PRs.
- [Heartbeat bleibt nach Abbruch bestehen] → Löschen nach Endbericht, auch beim endgültigen Abbruch des Batches.
- [Regeltext wächst] → kurze Absätze, Spec-Anforderungen unter 500 Zeichen.
