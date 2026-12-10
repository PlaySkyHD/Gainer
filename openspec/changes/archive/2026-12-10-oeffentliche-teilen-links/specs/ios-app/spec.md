## ADDED Requirements

### Requirement: Geteilte Links unter Mehr

Unter „Mehr“ › „Daten & Sync“ SHALL die Zeile „Geteilte Links“ die Liste der aktiven Links öffnen: je Link Titel, Art und „bis <Datum>“ oder „bis beendet“, neueste zuerst. Wischen nach links und das Detail-Sheet bieten „Beenden“ mit dem Dialog „Link beenden?“ und „Wer den Link öffnet, sieht danach nur ‚Link nicht mehr gültig‘.“. Ohne Links SHALL der Leerzustand, ohne Verbindung „Geteilte Links sind ohne Verbindung nicht verfügbar.“ mit „Erneut versuchen“ erscheinen.

#### Scenario: Link beenden
- **GIVEN** der Nutzer hat zwei aktive Links
- **WHEN** er bei einem nach links wischt, „Beenden“ tippt und im Dialog bestätigt
- **THEN** fehlt der Link in der Liste und der Server hat ihn gelöscht

#### Scenario: Leerzustand
- **GIVEN** der Nutzer hat keine aktiven Links
- **WHEN** er „Geteilte Links“ öffnet
- **THEN** steht „Noch keine geteilten Links. Teile ein Training oder einen Tag über ‚Weitere Aktionen‘.“

### Requirement: Datenschutzseite nennt geteilte Seiten

Die Seite `/datenschutz` MUST einen Abschnitt „Geteilte Seiten“ enthalten: was öffentlich wird, wer zugreift (jeder mit dem Link, Messenger für die Vorschau), wie lange (Ablauf, Beenden löscht sofort, Abgelaufenes spätestens nach einer Stunde), keine Suchmaschinen, keine Kontodaten und wie man beendet. „Rechtsgrundlagen“ MUST die Einwilligung beim Erstellen jedes Links nennen, „Empfänger und Drittländer“ die Empfänger des Links und deren Messenger.

#### Scenario: Abschnitt vorhanden
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Geteilte Seiten“, „spätestens nach einer Stunde“ und „Suchmaschinen“
- **AND** sie nennt die Einwilligung beim Erstellen eines Links und dass das Beenden sie widerruft
