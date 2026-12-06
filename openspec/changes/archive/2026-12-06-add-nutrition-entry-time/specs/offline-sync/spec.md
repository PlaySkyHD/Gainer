# offline-sync

## ADDED Requirements

### Requirement: Ernährungstage einmalig neu laden

Die App SHALL nach dem Update einmalig alle lokal gespeicherten Ernährungstage ohne wartende Änderung oder offenen Konflikt verwerfen und vollständig neu vom Server ziehen. Wartende Outbox-Einträge MUST erhalten bleiben und gesendet werden. Der Server SHALL nach der Migration für jeden betroffenen Ernährungstag einen neuen Feed-Eintrag mit Uhrzeiten anbieten, ohne die Version des Tags zu erhöhen.

#### Scenario: Update mit lokalen Tagen
- **GIVEN** die App hat 30 Ernährungstage lokal und eine wartende Änderung an heute
- **WHEN** die aktualisierte App startet und synchronisiert
- **THEN** zeigen alle Tage die Uhrzeiten vom Server und die wartende Änderung wird ohne Konflikt gesendet
