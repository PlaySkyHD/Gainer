## MODIFIED Requirements

### Requirement: Neue Ressourcen nur für Apps, die sie kennen

Jeder Ressourcentyp SHALL ein Mindestprotokoll haben; ein Pull ohne `protocolVersion` MUST als Protokoll 3 gelten. Der Server DARF einem Client keine Änderung eines Typs liefern, den dessen Protokoll nicht kennt, und MUST davor anhalten; ist davor nichts zu liefern oder registriert sich ein solcher Client bei einem Konto mit solchen Änderungen, antwortet er mit `upgrade_required`. `UserProfile` verlangt Protokoll 8, `CardioSession` 9, `DailyActivityDay` 10.

#### Scenario: Alte App nach dem ersten Wasser

- **GIVEN** ein Gerät des Kontos hat Wasser erfasst und ein zweites Gerät hat eine App mit Protokoll 3
- **WHEN** das zweite Gerät synchronisiert
- **THEN** antwortet die Registrierung mit `upgrade_required`, die App zeigt „Aktualisiere die App, um die Synchronisierung fortzusetzen.“ und behält ihre offenen Änderungen

#### Scenario: Pull ohne Protokollangabe

- **GIVEN** der Feed enthält eine Check-in-Änderung und danach eine Wasser-Änderung
- **WHEN** ein Client ohne `protocolVersion` abruft
- **THEN** erhält er die Check-in-Änderung mit Protokoll 3 in der Antwort, und der nächste Abruf ab diesem Cursor endet mit `upgrade_required`

#### Scenario: Neue App

- **GIVEN** derselbe Feed
- **WHEN** eine App mit Protokoll 4 abruft
- **THEN** erhält sie beide Änderungen und die Antwort meldet Protokoll 4

#### Scenario: App mit Protokoll 7 nach dem ersten Profil

- **GIVEN** ein Gerät des Kontos mit Protokoll 8 hat das Profil gespeichert
- **WHEN** eine App mit Protokoll 7 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 8 erhält das Profil

#### Scenario: App mit Protokoll 8 nach einer Cardio-Einheit

- **GIVEN** ein Gerät des Kontos mit Protokoll 9 hat eine Laufeinheit gespeichert
- **WHEN** eine App mit Protokoll 8 desselben Kontos abruft, sich registriert oder eine Cardio-Einheit sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und eine App mit Protokoll 9 erhält die Einheit

#### Scenario: App mit Protokoll 9 nach Tagesaktivität

- **GIVEN** ein Gerät des Kontos mit Protokoll 10 hat Tagesaktivität aus Apple Health gespeichert
- **WHEN** eine App mit Protokoll 9 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 10 erhält die Tage
