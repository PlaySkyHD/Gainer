---
name: create-pull-request
description: Erstelle oder finde den Pull Request eines vorbereiteten Feature-Branches, mit Issue-Verknüpfung, Prüfbelegen und T3-Registrierung.
metadata:
  layer: "1"
---

# Create Pull Request

Lies [die Architektur](../architecture.md). Eingabe: Repository, gepushter Feature-Branch, Basis (main), Issue, Change und Prüfbelege. Der Auftrag muss das Erstellen des PR umfassen.

Prüfe Remote-Branch/Head-SHA und den zugehörigen vollständigen Diff. Suche zuerst einen bestehenden PR für diesen Branch und dieses Ziel; verwende ihn bei Wiederaufnahme. Erzeuge einen PR pro Thema. Titel und Body beschreiben Problem und Ergebnis, OpenSpec-Change, relevante Prüfungen und materielle Einschränkungen; `Fixes #<n>` verknüpft das Issue. Keine erfundenen Testbelege.

Nutze GitHub-Tools oder `gh pr create --repo <repo> --base main --head <branch> --title <titel> --body-file <datei>`. Bei unklarer Antwort vor Wiederholung nach existierendem PR suchen. Mehrzeiligen Body über Datei/strukturierte Argumente, niemals Shell-Interpolation. `gh pr edit` ist hier defekt; Aktualisierungen per REST PATCH auf `repos/<repo>/pulls/<n>`.

Sofort `link_pull_request` mit voller URL aufrufen, falls T3 es anbietet; Fehler ausdrücklich berichten. Bei Stack jeden betroffenen PR verknüpfen. Liefere URL, Nummer, Head/Basis und ob neu oder wiederverwendet. Dieser Skill führt keinen Review, Watch oder Merge aus.
