## ADDED Requirements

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
- **THEN** zeigt das Widget die übernommenen Werte; beim Sync nach „Lokalen Stand erzwingen“ erst nach dem Schließen von „Sync & Gerät“ oder der Rückkehr in die App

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

### Requirement: Werte im Widget ausblenden

Unter „Mehr“ SHALL der Schalter „Werte im Widget zeigen“ stehen, standardmäßig an und nur auf diesem Gerät gespeichert. Ist er aus oder kein Konto angemeldet, MUST der gemeinsame Speicher weder Planname noch Werte enthalten. Persönliche Werte MUST als sensibel markiert sein, damit iOS sie bei gesperrtem Gerät ausblenden kann. Ausgeblendet SHALL das runde Widget sichtbar nur „Gainer öffnen“ zeigen.

#### Scenario: Schalter ausschalten
- **GIVEN** das Widget zeigt Plan und Kalorien
- **WHEN** der Nutzer „Werte im Widget zeigen“ ausschaltet
- **THEN** zeigt das Widget „Werte ausgeblendet“ und „Gainer öffnen“, und im gemeinsamen Speicher stehen weder Planname noch Werte

#### Scenario: Schalter ausschalten, rundes Widget
- **GIVEN** das runde Widget auf dem Sperrbildschirm zeigt den Kalorienbogen
- **WHEN** der Nutzer „Werte im Widget zeigen“ ausschaltet
- **THEN** zeigt es nur „Gainer öffnen“, und VoiceOver liest „Werte ausgeblendet“ und „Gainer öffnen“

#### Scenario: Schreiben scheitert
- **GIVEN** der gemeinsame Speicher ist nicht verfügbar
- **WHEN** der Nutzer den Schalter umlegt
- **THEN** springt der Schalter zurück und eine Fehlermeldung erscheint

#### Scenario: Gespeicherte Wahl nicht lesbar
- **GIVEN** das Widget zeigt Werte und die App kann die gespeicherte Wahl nicht lesen
- **WHEN** der Nutzer „Werte im Widget zeigen“ ausschaltet
- **THEN** steht der Schalter wieder auf an, und eine Fehlermeldung erscheint

#### Scenario: Abmelden und Kontowechsel
- **GIVEN** das Widget zeigt Werte von Konto A
- **WHEN** Konto A abgemeldet wird und ein Schreibvorgang von Konto A verspätet eintrifft
- **THEN** wird er abgewiesen und das Widget zeigt „Gainer öffnen“

#### Scenario: Sitzung endet bei geschlossener App
- **GIVEN** das Widget zeigt Werte und das Konto wird gesperrt, während die App nicht läuft
- **WHEN** die App das nächste Mal startet und kein Konto öffnet
- **THEN** entfernt sie den Stand aus dem gemeinsamen Speicher

## MODIFIED Requirements

### Requirement: Privacy Manifest und Anzeigename

Die iOS-App SHALL auf dem Home-Bildschirm „Gainer“ heißen; übrige Info.plist-Werte MUST nur wie in den Anforderungen dieser Spec geändert werden. Die Privacy Manifeste von Runner und Widget-Extension MUST `NSPrivacyTracking` = false angeben. Das Runner-Manifest MUST die gesammelten Datentypen und die genutzten Required-Reason-APIs vollständig deklarieren, wie in den Szenarien festgelegt.

#### Scenario: Anzeigename
- **GIVEN** die App ist aus `apps/mobile/ios/Runner/Info.plist` gebaut
- **WHEN** der Nutzer den Home-Bildschirm ansieht
- **THEN** heißt die App „Gainer“
- **AND** `CFBundleIdentifier` bleibt `$(PRODUCT_BUNDLE_IDENTIFIER)`

#### Scenario: Runner-Manifest deklariert Datenerhebung ohne Tracking
- **WHEN** das Privacy Manifest des Runners gelesen wird
- **THEN** ist `NSPrivacyTracking` false und `NSPrivacyTrackingDomains` leer
- **AND** es nennt genau `EmailAddress`, `UserID`, `Health`, `Fitness`, `PreciseLocation`, `PhotosorVideos`, `OtherUserContent`, `CustomerSupport` und `OtherDataTypes`, jeweils mit `Linked` = true, `Tracking` = false und dem einzigen Zweck `NSPrivacyCollectedDataTypePurposeAppFunctionality`
- **AND** es nennt UserDefaults mit `CA92.1` und `1C8F.1` sowie Dateizeitstempel mit `C617.1`, weil die gebündelte SQLite kein eigenes Manifest mitbringt

#### Scenario: Widget-Manifest ohne Tracking
- **WHEN** das Privacy Manifest der Widget-Extension gelesen wird
- **THEN** ist `NSPrivacyTracking` false und es nennt als einzige Required-Reason-API UserDefaults mit `1C8F.1`, weil das Widget „Heute“ die App Group liest
