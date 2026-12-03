## Why

Ein Client, der MRTR und Elicitation meldet, die Rückfrage aber nicht anzeigt, kann kein Schreib-Tool mit Bestätigung ausführen (#547). Claude Code beantwortet die Rückfrage ohne Dialog mit `cancel`. `ConnectorConfirmations.Check` wertet jede Antwort außer einer Zustimmung als Ablehnung und liefert `Declined` ohne `confirmationToken`. Den Token-Weg, den die Tool-Beschreibungen ankündigen, erreicht der Assistent so nie; im Produktionslog kam die Wiederholung 604 ms nach der Rückfrage.

## What Changes

- Antwortet der Client auf die Rückfrage mit `cancel` oder gar nicht, liefert der Server `ConfirmationRequired` mit Zusammenfassung und Token, wie bei einem Client ohne Elicitation. Der Assistent fragt dann im Gespräch nach.
- Eine ausdrückliche Ablehnung (`decline` oder Zustimmung ohne `confirm: true`) endet weiter als `Declined` ohne Token. Eine Zustimmung zu einer abgelaufenen oder veralteten Rückfrage liefert Vorschau und Token mit Hinweis statt einer Meldung „abgelehnt“.
- Der Server protokolliert Tool, gesendete Action und ob der RequestState passt, ohne Inhalte der Rückfrage.

Gilt für alle 25 Tools mit Bestätigung, da alle über `ConnectorConfirmations.Check` laufen. Non-Goals: keine Änderung an Claude Code oder T3.

## Capabilities

### Modified Capabilities
- ai-connector: Die Anforderung „Bestätigung vor Ändern und Löschen“ unterscheidet abgebrochene von abgelehnten Rückfragen.
