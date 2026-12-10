## ADDED Requirements

### Requirement: Teilen-Links über den Connector

Der MCP-Server SHALL `create_share_link`, `list_share_links` und `revoke_share_link` anbieten, nur für Links des verbundenen Kontos. `create_share_link` MUST ohne gültiges Bestätigungstoken nur eine Zusammenfassung (Art, Titel, Enthalten, Ausgeblendet, Gültig bis, öffentlich für alle mit dem Link) samt Token liefern; erst mit Token entsteht der Link und das Ergebnis nennt einmalig die absolute Adresse. `revoke_share_link` MUST bestätigt werden. Ohne Schreibrecht fehlen beide Schreib-Tools.

#### Scenario: Erstellen eines Links braucht Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat das beendete Training „Push A“
- **WHEN** der Assistent `create_share_link` ohne Token aufruft
- **THEN** entsteht kein Link und das Ergebnis nennt die Zusammenfassung und ein Bestätigungstoken
- **AND** erst der Aufruf mit denselben Argumenten und dem Token erstellt den Link und liefert die Adresse `https://<server>/s/<token>`

#### Scenario: Fremde Links
- **GIVEN** Nutzer A hat einen Link, Nutzer B ist verbunden
- **WHEN** der Assistent von Nutzer B `list_share_links` aufruft, `revoke_share_link` mit der Id des Links von A versucht und `create_share_link` für ein Training von A versucht
- **THEN** enthält die Liste den Link nicht, das Beenden meldet „nicht gefunden“ und der Link von A bleibt gültig, und für das fremde Training entsteht kein Link

#### Scenario: Ohne Schreibrecht
- **GIVEN** der Assistent ist nur lesend verbunden
- **WHEN** er die Tools auflistet
- **THEN** fehlen `create_share_link` und `revoke_share_link`, und `list_share_links` ist vorhanden
