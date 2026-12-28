# Design

## Entscheidungen

- **Verbindungsstand:** `AssistantConnections` je `AccountScope`, nach dem Muster von `ApiShareLinkRepository.activeCount`: `connected` (null = unbekannt), `list()`, `remove(id)` und das stille `refresh()` für „Mehr“ mit höchstens einer Anfrage gleichzeitig. `MobileAuthController.listConnectors` und `removeConnector` leiten dorthin, damit Screen, Hinweis und „Mehr“ denselben Stand teilen. Eine ältere Antwort überschreibt keinen neueren Stand, und nach dem Trennen stimmt der Stand ohne neue Abfrage. „Mehr“ lädt beim Öffnen des Tabs, nach der Rückkehr aus einer Unterseite und wenn die App wieder nach vorn kommt. Trifft das auf eine laufende Anfrage, folgt danach noch eine, weil die laufende eine Verbindung aus dem Browser nicht kennt. Der Hinweis liest den Merker direkt vor dem Anzeigen erneut.
- **Merker:** `assistantPrompt:state` = `done` in den Sync-Metadaten der lokalen Kontodatenbank, wie `firstSteps:state`. Er wird nicht synchronisiert und verschwindet mit dem Konto. Hinweis und Auswahl teilen ihn.
- **Zeitpunkt:** `AssistantPrompt` liegt zwischen `ReleaseNotesPrompt` und `MobileShell` und entscheidet höchstens einmal je App-Start und Konto. Es wartet auf die Entscheidung von „Neu in Gainer“ und auf `FirstSteps.phase`. Beides samt den schon entschiedenen Konten hält der App-Zustand in `StartPromptState`, weil die Widgets bei jedem Öffnen eines Kontos neu entstehen.
- **Kein Hinweis in diesem Start:** „Neu in Gainer“ gezeigt, laufendes Training, Cardio-Entwurf, Ladefehler, andere Route oben, offene Unterseite im sichtbaren Tab oder fokussiertes Textfeld. Der Merker bleibt leer. Offline und bei offener Einladung wartet das Widget.
- **„Persönliche Daten“:** Öffnet die App die Seite bei einem neuen Konto von selbst, wartet das Widget und prüft nach dem Schließen im selben Start erneut. Bedingung 6 des Issues hätte die Auswahl für neue Konten sonst fast immer auf den nächsten Start verschoben, entgegen Akzeptanzkriterium 2.
- **Verbunden:** Enthält eine geladene Liste einen Assistenten, setzt die App den Merker still, egal welcher Screen sie geladen hat. Nach einem bewussten Trennen kommt so kein Hinweis.
- **Schließen:** Nur ein `pop` (Tasten, Wischen, X, Hintergrund) setzt den Merker. Entfernt die App das Sheet selbst, etwa für eine Einladung, die Gesundheits-Einwilligung oder beim Schließen des Kontos, bleibt er leer.
- **Adresse:** `connectorMcpUrl` leitet die MCP-Adresse aus der App-Konfiguration ab; die Anleitung bekommt den Controller statt der Adresse.
- **Freigabeseite:** „unter Mehr“ ohne Namen des Eintrags, damit der Satz auch für ältere App-Versionen stimmt.

## Verworfen

- Merker auf dem Server: Der Hinweis gilt je Gerät.
- Merker in den Installations-Metadaten: gilt nicht je Konto.

## Grenzen

- Scheitert das Speichern des Merkers, erscheint das Sheet beim nächsten Start erneut.
- Schließt ein Deep Link (Widget, Live-Aktivität) das offene Sheet, gilt es als gesehen.
