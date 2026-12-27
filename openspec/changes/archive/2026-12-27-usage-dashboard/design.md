# Design

## Summen statt Ereignisse

`UsageCounters` zählt im Arbeitsspeicher je Bereich, Name und Ergebnis. `UsageReportWorker` schreibt die Zähler alle 15 Minuten und beim Beenden, danach beginnen sie bei 0. Eine Zeile je Aktion zeigte bei wenigen Nutzern das Verhalten Einzelner und wurde verworfen. Ein Absturz verliert höchstens 15 Minuten Zähler; das ist für eine Übersicht hinnehmbar.

## Aktive Konten

Aktiv ist ein freigeschaltetes Konto, dessen Sitzung (`DeviceSession.LastUsedAt`) im Fenster angemeldet oder erneuert wurde. Zugriffstoken gelten 15 Minuten, die Angabe ist also etwa so genau. Die Datenbank gruppiert je Konto und Sitzungsart; ins Log gelangen nur die Anzahlen.

## Namen

Tool-Namen kommen vom registrierten Tool. Sync-Operationen sendet der Client; bei Ablehnung zählt ein Name nur, wenn er in `SyncOperations` steht, sonst `unknown`. Bei Erfolg hat ihn `SyncMutationExecutor` bereits geprüft.

## Verworfen

- Konto-Pseudonyme: Entscheidung des Nutzers, nur Summen.
- Prometheus: zweiter Dienst und Transportweg ohne Mehrwert für diese Fragen.
