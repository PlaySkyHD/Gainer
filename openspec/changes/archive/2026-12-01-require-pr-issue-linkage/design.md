# Entscheidungen
- L1 create-pull-request verwendet einen eigenen Python-Helfer über gh api mit JSON auf stdin; keine weiteren Skill-Aufrufe und keine Shell-Interpolation.
- addCloseIssueReferences erzeugt die manuelle Zuordnung; closingIssuesReferences(userLinkedOnly: true) verifiziert sie. Auch manuelle Links können Issues schließen: Teil-PRs müssen ein eigenes Teil-Issue verwenden.
- pull_request_target und workflow_dispatch führen nur den Helfer aus dem vertrauenswürdigen Default-Branch aus. Der Helfer veröffentlicht Issue linkage am frisch gelesenen PR-Head; API-Fehler schlagen fehl. Keine Labels als Umgehung; nur tatsächliche Dependabot-Bot-Autorschaft im selben Repository ist ausgenommen.
- Manuelle Link-Änderungen haben keinen hier vorausgesetzten eigenen Actions-Trigger. Der Skill stößt den Check nach dem Verknüpfen gezielt an. Dispatch und Re-Run lesen stets den aktuellen Remote-Stand.
- Der neue Target-Workflow läuft erst nach Aufnahme in den Default-Branch. Offline-Tests prüfen die Logik bereits in diesem PR; Aktivierung als erforderlicher Statuscheck ist anschließend möglich.
