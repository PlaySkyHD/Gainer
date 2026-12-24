## MODIFIED Requirements

### Requirement: Widget Heute

Die App SHALL ein Widget „Heute“ für den Home-Bildschirm (klein, mittel) und den Sperrbildschirm (rund, rechteckig) mit Plan des Tages, übrigen Kalorien und Protein anbieten. Die Werte MUST denen der Übersicht entsprechen. Ab dem nächsten lokalen Tag MUST es ohne neue Daten nur den Plan und keine Kalorien zeigen, nach sieben Tagen nur „Gainer öffnen“.

#### Scenario: Werte wie in der Übersicht
- **GIVEN** heute ist „Beine“ geplant, von 2.400 kcal sind 2.120 gegessen und von 180 g Protein 140 g
- **WHEN** der Nutzer das rechteckige Widget auf dem Sperrbildschirm ansieht
- **THEN** steht dort „Heute: Beine“ und „280 kcal übrig · Protein 40 g offen“

#### Scenario: Über dem Ziel
- **GIVEN** von 2.400 kcal sind 2.520 gegessen
- **WHEN** der Nutzer das kleine Widget ansieht
- **THEN** steht dort „120“ und „kcal über Ziel“

#### Scenario: Neuer Eintrag
- **GIVEN** das Widget ist eingerichtet und die App ist offen
- **WHEN** der Nutzer eine Mahlzeit speichert
- **THEN** ist der neue Stand spätestens zwei Sekunden später oder beim Verlassen der App geschrieben

#### Scenario: Abgebrochener Sync
- **GIVEN** ein Sync hat neue Mahlzeiten von heute schon übernommen
- **WHEN** er danach mit einem Fehler abbricht
- **THEN** zeigt das Widget die übernommenen Werte

#### Scenario: Sync nach dem Erzwingen
- **GIVEN** die Seite „Sync & Gerät“ ist offen und auf dem Server liegt eine neue Mahlzeit von heute
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt und der folgende Sync die Mahlzeit übernimmt
- **THEN** ist der neue Stand spätestens zwei Sekunden nach dem Ende des Syncs geschrieben, während die Seite offen bleibt

#### Scenario: Neuer Tag ohne geöffnete App
- **GIVEN** der letzte Stand ist von gestern und enthält für heute den Plan „Rücken“
- **WHEN** Mitternacht nach der lokalen Zeit des iPhones vorbei ist
- **THEN** zeigt das Widget „Rücken“ ohne Kalorien und Protein

#### Scenario: Unlesbarer Stand
- **GIVEN** der gespeicherte Stand hat eine unbekannte Schemaversion oder ist defekt
- **WHEN** iOS das Widget lädt
- **THEN** zeigt es „Gainer öffnen“ und stürzt nicht ab

#### Scenario: Tippen
- **GIVEN** das mittlere Widget zeigt Plan und Ernährung
- **WHEN** der Nutzer rechts auf die Ernährung tippt
- **THEN** öffnet die App die Ernährung, ohne etwas zu ändern
