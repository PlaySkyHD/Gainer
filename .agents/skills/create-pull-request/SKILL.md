---
name: create-pull-request
description: Erstelle oder finde den Pull Request eines vorbereiteten Feature-Branches, mit Issue-Verknüpfung, Prüfbelegen und T3-Registrierung.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/create-pull-request/scripts/issue_linkage.py"]
---

# Create Pull Request

Lies [die Architektur](../architecture.md). Eingabe: Repository, gepushter Feature-Branch, Basis (main), Issue, Change und Prüfbelege. Der Auftrag muss das Erstellen des PR umfassen.

Prüfe Remote-Branch/Head-SHA und den zugehörigen vollständigen Diff. Suche zuerst einen bestehenden PR für diesen Branch und dieses Ziel; verwende ihn bei Wiederaufnahme. Erzeuge einen PR pro Thema. Titel und Body beschreiben Problem und Ergebnis, OpenSpec-Change, relevante Prüfungen und materielle Einschränkungen. Verwende `Issue: #<n>` als normalen Verweis und stelle die schließende Zuordnung anschließend manuell unter Development her. Keine erfundenen Testbelege.

Nutze GitHub-Tools oder `gh pr create --repo <repo> --base main --head <branch> --title <titel> --body-file <datei>`. Ausnahme gestapelter PR: nur gemäß deliver-issues. Bei unklarer Antwort vor Wiederholung nach existierendem PR suchen. Mehrzeiligen Body über Datei/strukturierte Argumente, niemals Shell-Interpolation. `gh pr edit` ist hier defekt; Aktualisierungen per REST PATCH auf `repos/<repo>/pulls/<n>`.

Sofort `link_pull_request` mit voller URL aufrufen, falls T3 es anbietet; Fehler ausdrücklich berichten. In einem delegierten Lauf ohne eigenen Thread stattdessen die URL an den Aufrufer zurückgeben; dieser verknüpft (siehe deliver-issues). Bei mehreren PRs eines Issues jeden verknüpfen beziehungsweise melden. Liefere URL, Nummer, Head/Basis und ob neu oder wiederverwendet. Dieser Skill führt keinen Review, Watch oder Merge aus.

Nach T3-Registrierung oder Meldung an den Aufrufer, also auch in delegierten Läufen und bei wiederverwendeten PRs, das konkrete beauftragte Issue manuell verknüpfen und verifizieren:

Verwende im initialen Body einen normalen Verweis wie `Issue: #123`. Im Live-Test hat eine bereits automatisch erkannte `Fixes #123`-Referenz verhindert, dass die Mutation anschließend als manuelle Zuordnung sichtbar wurde. Bei einem bestehenden PR mit schließendem Body-Keyword für das Ziel-Issue diesen Verweis zuerst durch einen normalen Issue-Verweis ersetzen, dann den Helfer erneut ausführen und die manuelle Verifikation abwarten. Die manuelle Verknüpfung übernimmt das Schließen weiterhin selbst.

```bash
python3 .agents/skills/create-pull-request/scripts/issue_linkage.py link --repo <owner/repo> --pr <pr> --issue <issue>
```

Der Helfer nutzt gh api graphql mit addCloseIssueReferences und prüft closingIssuesReferences(userLinkedOnly: true); keine Browser-Anmeldung nötig. Fehlende Rechte oder fehlgeschlagene Verifikation als blocked-linkage melden, nicht als erfolgreiche Zuordnung ausgeben. Ein PR-Auftrag ohne Issue braucht zuerst ein eindeutig zugeordnetes Issue; keines nur zum Beschönigen des Checks erfinden. Auch manuelle Links sind schließende Referenzen: Teil-PRs müssen ein passendes Teil-/Sub-Issue verwenden und dürfen einen unerfüllten Parent nicht als schließend verknüpfen.

Meldet `scripts/pr_wait.py` „pull_request runs missing on the head“, hat GitHub am Head keine `pull_request`-Läufe von CI, OpenSpec, Skill architecture oder Issue linkage angelegt (PR #759). Den PR per REST schließen und wieder öffnen: `gh api -X PATCH repos/<owner/repo>/pulls/<pr> -f state=closed`, danach `gh api -X PATCH repos/<owner/repo>/pulls/<pr> -f state=open`. Danach verspätete Originalläufe abwarten: Bricht ein solcher Lauf die neuen über ihre Concurrency-Gruppe ab, sind die abgebrochenen Jobs bis zum Abschluss der jüngsten Läufe keine Codefehler. Erst den nächsten `pr_wait`-Bericht nach deren Ende bewerten. „pull_request runs not created yet“ in den ersten 5 Minuten nach dem Anlegen heißt nur warten.

Nach Link-Änderung den Metadaten-Check am aktuellen Head neu auswerten. `scripts/pr_wait.py` bewertet am Head je Name den jüngsten Check, auch den Job „Verify issue linkage metadata“ des PR-Laufs (`pull_request`). Ein Dispatch-Lauf veröffentlicht zwar den Check „Issue linkage“ am Head, sein Job hängt aber am `main`-Commit und ersetzt dort weder `failure` (PR-Lauf vor der Verknüpfung) noch `cancelled`. Weil beide Läufe die Concurrency-Gruppe `issue-linkage-<pr>` mit `cancel-in-progress` teilen, bricht ein Dispatch einen laufenden PR-Lauf außerdem ab (PRs #482, #487, #491, #503). Deshalb:

1. `gh run list --repo <owner/repo> --workflow issue-linkage.yml --event pull_request --commit <head> --limit 1 --json databaseId,status,conclusion` lesen.
2. Läuft der Lauf noch, mit `gh run watch <id> --repo <owner/repo>` abwarten.
3. Endet er nicht mit `success`, ihn mit `gh run rerun <id> --repo <owner/repo>` neu starten und erneut abwarten. Der neue Versuch prüft die aktuelle Zuordnung. Endet der Lauf mit `startup_failure` oder lehnt GitHub den Rerun ab („cannot be rerun; its workflow file may be broken“), hat er keinen Job gestartet und keinen Check-Run am Head angelegt; weiter mit Schritt 4.
4. Nur wenn die übrigen `pull_request`-Läufe am Head existieren und von `issue-linkage.yml` keiner existiert oder keiner einen Job gestartet hat (`startup_failure`), den Check per `gh workflow run issue-linkage.yml --repo <owner/repo> --ref main -f pr_number=<pr>` anstoßen. Ein Lauf mit `startup_failure` läuft nicht mehr, der Dispatch bricht also keinen PR-Lauf ab. Ein Body-Edit startet nur einen weiteren PR-Lauf und hilft dabei nicht.

Der Check hängt am jeweiligen Head. Nach jedem weiteren Push die Schritte 1 bis 4 am neuen Head wiederholen.

Ein Link-Änderungsereignis wird nicht als automatischer Workflow-Trigger vorausgesetzt. Vor erstmaliger Aufnahme des Workflows in main ist Dispatch noch nicht verfügbar; dann die verifizierte Zuordnung ausweisen und den Check nicht als live bestanden behaupten. Ergebnis enthält Issue-URL und manualLinkVerified zusätzlich zum PR. Ein bloßer Body-Link reicht nicht.
