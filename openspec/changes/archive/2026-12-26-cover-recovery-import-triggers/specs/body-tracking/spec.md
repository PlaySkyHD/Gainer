## MODIFIED Requirements

### Requirement: Erholungswerte aus Apple Health

Nach der gemeinsamen Health-Anfrage MUST die App bei Start und Rückkehr je lokalem Tag der letzten 35 Tage Schlaf (Zu Bett bis Aufgestanden, 18:00 Vortag bis 14:00), den jüngsten Ruhepuls und das Mittel der HRV (SDNN) im Schlaffenster als `DailyRecoveryDay` speichern, nur bei Änderung. Ein fehlender Wert MUST leer bleiben, nie 0, und DARF keinen gespeicherten löschen. Nächte nur aus Gainer-Proben zählen nicht. Check-ins MUST unverändert bleiben.

#### Scenario: Werte ohne Check-in
- **GIVEN** Apple Health enthält für heute Schlaf von 23:10 bis 6:45, Ruhepuls 56 bpm und SDNN 48 und 53 ms um 2:00 und 5:00 Uhr, und es gibt keinen Check-in
- **WHEN** die App startet oder zurückkehrt
- **THEN** sind für heute 455 Minuten Schlaf, Ruhepuls 56 bpm und HRV 51 ms gespeichert, und es entsteht kein Check-in

#### Scenario: HRV nur aus dem Schlaf
- **GIVEN** SDNN-Proben um 3:00 Uhr mit 50 ms und um 15:00 Uhr mit 20 ms bei Schlaf von 23:10 bis 6:45
- **WHEN** die App übernimmt
- **THEN** ist die HRV des Tages 50 ms; ohne Schlaf in Apple Health bleibt sie leer

#### Scenario: Unverändert oder nicht mehr geliefert
- **GIVEN** für gestern sind Schlaf, Ruhepuls und HRV gespeichert
- **WHEN** Apple Health dieselben Werte oder für gestern nichts mehr liefert
- **THEN** speichert die App nichts neu, und die gespeicherten Werte bleiben

#### Scenario: Eigener Check-in bleibt
- **GIVEN** der Check-in von heute hat 420 Minuten Schlaf, Ruhepuls 60 bpm und HRV 40 ms, und Apple Health liefert andere Werte
- **WHEN** die App übernimmt
- **THEN** bleibt der Check-in unverändert

#### Scenario: Eigene Schlafproben
- **GIVEN** die Nacht enthält nur Schlafproben, die Gainer geschrieben hat
- **WHEN** die App übernimmt
- **THEN** bleiben Schlaf und HRV des Tages leer

#### Scenario: Ruhepuls noch nicht freigegeben
- **GIVEN** Gainer hat vor einem Update nach Schlaf und HRV gefragt, nach dem Ruhepuls aber noch nicht
- **WHEN** die App startet oder zurückkehrt
- **THEN** übernimmt sie Schlaf und HRV, der Ruhepuls bleibt leer, und es erscheint kein Dialog

#### Scenario: Dialog beantwortet
- **GIVEN** eine Health-Funktion stellt nach einer Nutzeraktion die gemeinsame Health-Anfrage, und diese zeigt einen Dialog
- **WHEN** der Nutzer ihn beantwortet
- **THEN** übernimmt die App die Werte sofort; eine spätere Anfrage ohne Dialog löst für sich allein keinen weiteren Abruf aus
