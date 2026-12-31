# ios-app Specification

## Purpose
Gainer ist eine Flutter-App für iOS und der einzige Client der API. Sie nutzt native Kamera, Widgets und Kurzbefehle als kontrollierte Einstiege und wird über CI und TestFlight ausgeliefert.

## Requirements

### Requirement: Kontogebundene Requests

Die App MUST eingeladene Konten über Bearer-Tokens nutzen (siehe `account-access`). Sync- und Übergabe-Requests MUST `X-Gainer-Account-Id` mit der lokalen Konto-ID mitsenden. Weicht der Header vom angemeldeten Nutzer ab, MUST die API vor Datenrückgabe oder Seiteneffekt `409 account_changed` liefern; Requests ohne Header bleiben zulässig. Der Header ersetzt keine Anmeldung. Ein Kontowechsel DARF Daten des vorherigen Kontos weder anzeigen noch senden.

#### Scenario: Fremde Daten bleiben isoliert
- **GIVEN** Konto A besitzt lokale und ausstehende Daten
- **WHEN** Konto B angemeldet wird oder eine Ressource von A anfordert
- **THEN** zeigt und sendet der Client ausschließlich B-Daten und die API verweigert fremde Ressourcen unabhängig von übergebenen IDs

#### Scenario: Konto wechselt während eines Syncs
- **GIVEN** ein Sync-Client hat Konto A lokal gebunden, der Request trägt aber den Access-Token von Konto B
- **WHEN** der Client `GET /api/v1/sync/changes` oder eine Sync- bzw. Übergabe-Schreiboperation mit `X-Gainer-Account-Id: A` sendet
- **THEN** antwortet die API mit `409 account_changed` vor Datenrückgabe und vor jeder Zustandsänderung, und derselbe Request mit dem Token von A funktioniert

### Requirement: iOS-Bedienung und zugängliches Layout

Die iOS-App MUST die Schriften Geist und Geist Mono mit Dynamic Type, nachvollziehbare Navigation einschließlich Zurück-Geste, direktes Touch-Feedback und sinnvolle Haptik bieten. Layouts MUST Safe Areas, Tastatur, große Schrift, VoiceOver, Hell/Dunkel und reduzierte Bewegung berücksichtigen. Tastatur, Systemdialoge und Share-Sheet bleiben in der iOS-Systemschrift. Gesten und Übergänge MUST abbrechbar bleiben.

#### Scenario: Große Schrift und reduzierte Bewegung
- **GIVEN** große Systemschrift und reduzierte Bewegung sind aktiviert
- **WHEN** der Nutzer einen Ernährungseintrag bearbeitet und per Zurück-Geste navigiert
- **THEN** bleiben Pflichtfelder und Aktionen erreichbar, keine Inhalte überlaufen und die Rücknavigation bleibt ohne erzwungene große Bewegung verständlich

#### Scenario: Einladung in der App öffnen
- **GIVEN** ein gültiger Einladungslink oder ein vom Nutzer eingefügter Einladungstoken
- **WHEN** die App die Einladung nach Nutzeraktion öffnet
- **THEN** erfolgt keine automatische Annahme, der Nutzer bestätigt sein Passwort und ungültige oder abgelaufene Einladungen zeigen einen Fehler ohne Token-Logging

### Requirement: Bewegung reduzieren aus iOS

Ist in iOS „Bewegung reduzieren“ aktiv, SHALL die App überall ohne Bewegung oder nur mit Überblendung reagieren, wo sie reduzierte Bewegung vorsieht. Das MUST ab dem ersten Bild und beim Umschalten in der offenen App ohne Neustart gelten. Beim Umschalten MUST offene Seiten, Eingaben und Fokus erhalten bleiben. Aufklappende Bereiche und Sheets, die ihre Höhe ändern, MUST dann im selben Bild ihre neue Größe haben.

#### Scenario: Start mit aktiver Einstellung
- **GIVEN** „Bewegung reduzieren“ ist in iOS aktiv
- **WHEN** der Nutzer die App öffnet
- **THEN** gilt reduzierte Bewegung schon im ersten Bild

#### Scenario: Umschalten in der offenen App
- **GIVEN** eine Seite mit einer begonnenen Eingabe ist offen
- **WHEN** der Nutzer „Bewegung reduzieren“ ein- oder ausschaltet
- **THEN** folgt die App ohne Neustart, und Seite, Eingabe und Fokus bleiben erhalten

#### Scenario: Mengenschritt im Hinzufügen-Sheet
- **GIVEN** „Bewegung reduzieren“ ist aktiv und das Hinzufügen-Sheet ist offen
- **WHEN** der Nutzer ein Lebensmittel antippt und das Sheet zum Mengenschritt wechselt
- **THEN** hat das Sheet im selben Bild seine neue Höhe, ohne zu gleiten

### Requirement: Native Kamera und Fotoauswahl

Die App MUST nutzerinitiierte Kamera-/Barcode-Erfassung und systemeigene Fotoauswahl anbieten, Berechtigungen bedarfsgerecht anfordern und manuelle Eingabe bei Ablehnung erlauben. Label-/AI-Bildverarbeitung MUST die bestehenden Online-, Einwilligungs-, Format-/Größen- und Review-Regeln erhalten. Bilder DÜRFEN nicht in die Offline-Outbox oder normale Telemetrie gelangen.

#### Scenario: Kamera abgelehnt oder geschlossen
- **GIVEN** ein Lebensmittelentwurf ohne bestätigte Mutation
- **WHEN** Kamera-Zugriff abgelehnt oder Fotoauswahl abgebrochen wird
- **THEN** bleibt der Entwurf unverändert, manuelle Erfassung bleibt möglich und keine Bildübertragung erfolgt

#### Scenario: Scan überprüfen
- **GIVEN** ein unterstütztes Foto und aktive Sitzung mit Internet
- **WHEN** der Nutzer den Scan erlaubt und ein Ergebnis erhält
- **THEN** muss er Bezugsgröße und Werte prüfen und bestätigen, bevor ein lokaler Ernährungseintrag samt Outbox entsteht

### Requirement: Berührungen fremder Ansichten

Die App SHALL nur Berührungen verarbeiten, die in ihrer Flutter-Ansicht oder einer darin liegenden Plattformansicht begonnen haben. Berührungen, die iOS aus einer nativen Ansicht darüber (etwa Kamera oder Barcode-Scanner) weiterreicht, MUST in jeder Phase ohne Wirkung bleiben.

#### Scenario: Tipp in der Kamera
- **GIVEN** die Kamera liegt über der App
- **WHEN** iOS eine in der Kamera begonnene Berührung an die App weiterreicht
- **THEN** reagiert die App darunter nicht

#### Scenario: Berührung einer Plattformansicht
- **GIVEN** eine Seite mit eingebetteter Karte
- **WHEN** der Nutzer die Karte berührt
- **THEN** verarbeitet die App Beginn, Bewegung und Ende dieser Berührung

### Requirement: Bild in Fotos sichern

Die `Info.plist` des Runners MUST `NSPhotoLibraryAddUsageDescription` mit einem deutschen Text enthalten, der das Sichern des Jahresrückblick-Bildes in Fotos nennt. Die App DARF NICHT selbst auf die Fotomediathek zugreifen; gesichert wird nur, wenn der Nutzer im Teilen-Menü „Bild sichern“ wählt.

#### Scenario: Bild sichern
- **GIVEN** das Teilen-Menü mit dem Bild des Jahresrückblicks
- **WHEN** der Nutzer zum ersten Mal „Bild sichern“ wählt
- **THEN** zeigt iOS die Fotoabfrage mit diesem Text, und die App läuft weiter

### Requirement: Widget und Shortcuts als kontrollierte Einstiege

Die App MUST Home-Screen-Widgets (klein und mittel) für „Training öffnen“ und „Check-in öffnen“ und Kurzbefehle für „Training öffnen“, „Check-in öffnen“ und „Ernährung öffnen“ bereitstellen. Systemoberflächen DÜRFEN weder Passwörter/Sitzungstoken noch komplette Fitnessdaten speichern und außer „Satz auf dem Sperrbildschirm abhaken“ keine fachliche Mutation ohne In-App-Bestätigung ausführen. Veraltete, abgemeldete oder kontoübergreifende Einstiege MUST sicher in den Zugangspfad führen.

#### Scenario: Widget nach Kontowechsel
- **GIVEN** ein Widget wurde unter Konto A eingerichtet
- **WHEN** Konto B aktiv wird und das Widget geöffnet wird
- **THEN** werden keine A-Daten angezeigt und der Einstieg löst keine Aktion für A aus

#### Scenario: Shortcut ohne aktive Sitzung
- **GIVEN** ein Shortcut und keine gültige Sitzung
- **WHEN** der Nutzer den Shortcut ausführt
- **THEN** öffnet sich die App mit dem passenden Zugangspfad und führt keine versteckte Mutation aus

#### Scenario: Ausnahme nur für den gezeigten Satz
- **GIVEN** ein aktives Training und ein iPhone am Sperrbildschirm
- **WHEN** der Nutzer Widgets, Kurzbefehle und die Live-Aktivität bedient
- **THEN** ändert nur „Satz erledigt“ der Live-Aktivität Trainingsdaten, und zwar nur den gezeigten Satz

### Requirement: Prüfung und Auslieferung

Ein Pull Request mit App-Änderung MUST Format, Analyse und Flutter-Tests auf Linux bestehen (Europe/Berlin, mit Goldens), bei nativer Änderung auch Simulator-Build und XCTests auf macOS, mit festgelegter Flutter- und Xcode-Version; Screenshots sind ausgesetzt. Signierter Build und TestFlight-Upload MUST nur manuell oder durch die zeitgesteuerte Erneuerung von `main` laufen, jeweils nach Simulator-Build und XCTests; ein Dispatch anderswo MUST sofort fehlschlagen. Die App-Targets baut nur die CI.

#### Scenario: Pull Request
- **GIVEN** ein Pull Request mit Änderungen nur unter `apps/mobile/lib`
- **WHEN** `ci.yml` den Workflow „Mobile CI“ aufruft
- **THEN** laufen Flutter-Checks und Flutter-Tests auf Linux, aber weder Simulator-Build noch XCTests, kein Signieren und kein Upload

#### Scenario: Pull Request mit nativer Änderung
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile/ios`
- **WHEN** `ci.yml` den Workflow „Mobile CI“ aufruft
- **THEN** laufen zusätzlich Simulator-Build und XCTests auf macOS, aber kein Signieren und kein Upload

#### Scenario: Testaufteilung vollständig
- **GIVEN** die Flutter-Tests laufen auf mehrere Shards verteilt
- **WHEN** eine Testdatei in keinem oder in zwei Shards läge
- **THEN** schlägt jeder Shard-Job fehl, bevor ein Test läuft

#### Scenario: TestFlight von einem Feature-Branch
- **GIVEN** ein Feature-Branch
- **WHEN** jemand den Upload nach TestFlight manuell für diesen Branch anfordert
- **THEN** wird der Signier-Job nicht ausgeführt und es werden keine Signier-Secrets gelesen
- **AND** schlägt ein Prüfjob ohne Secrets sofort mit dem Hinweis fehl, den Lauf von `main` auszulösen, sodass der Lauf rot endet

#### Scenario: Zeitgesteuerte Erneuerung
- **GIVEN** die TestFlight-Erneuerung ruft „Mobile CI“ aus einem `schedule`-Lauf auf `main` mit `upload_testflight` auf
- **WHEN** der Workflow läuft
- **THEN** läuft der Signier-Job mit den bestehenden Main- und Ancestor-Prüfungen und lädt nach TestFlight hoch
- **AND** Läufe aus `push` und `pull_request` signieren und laden weiterhin nicht hoch

### Requirement: Gesperrte Dart-Abhängigkeiten in der CI

Die CI MUST Dart-Pakete gesperrt aus `pubspec.lock` auflösen. Nur der Dependabot-Lock-Workflow darf ohne Lock-Datei auflösen, um eine veraltete `pubspec.lock` neu zu schreiben; dieser Job MUST ohne Secrets laufen.

#### Scenario: Pakete gesperrt auflösen
- **GIVEN** ein CI-Job, der Flutter über die gemeinsame Action einrichtet
- **WHEN** er die Dart-Pakete auflöst
- **THEN** nutzt er `--enforce-lockfile`

#### Scenario: Dependabot-Update der Pub-Pakete
- **GIVEN** ein Dependabot-PR, dessen `pubspec.yaml` nicht zur `pubspec.lock` passt
- **WHEN** der Dependabot-Lock-Workflow läuft
- **THEN** löst nur dessen Job ohne Secrets ohne Lock-Datei auf und liefert die neu geschriebene `pubspec.lock` als Patch

### Requirement: Kein Web-Client

Das Repository SHALL keinen Web-Client mehr enthalten. Die iOS-App MUST der einzige Client der API sein. Build, CI und Deploy MUST ohne Node.js und npm auskommen, ausgenommen der Job `lint` von `ci.yml`, der beides nur für die gepinnte OpenSpec-CLI in `tools/openspec` nutzt.

#### Scenario: CI ohne Node
- **GIVEN** ein Pull Request gegen `main`
- **WHEN** der Workflow „CI“ läuft
- **THEN** richtet außer im Job `lint` kein Schritt Node.js ein und kein anderer Schritt ruft `npm` oder `npx` auf

#### Scenario: Node nur für die Spec-Prüfung
- **GIVEN** ein Pull Request, der `openspec/` ändert
- **WHEN** der Job `lint` von `ci.yml` läuft
- **THEN** richtet er Node.js ein und installiert die CLI aus `tools/openspec`, und keine andere Stufe nutzt npm

#### Scenario: AppHost ohne Web-Ressource
- **GIVEN** der Aspire AppHost im Entwicklungsmodus
- **WHEN** seine Ressourcen aufgelistet werden
- **THEN** gibt es `postgres`, `gainer-db`, `backup-storage`, `backup-blobs` und `api`, aber keine Ressource `web`

### Requirement: Edge leitet nur API und Health weiter

Der Edge-Container SHALL `/api/v1/*` und `/health/*` an die API weiterleiten, `/.well-known/apple-app-site-association` selbst beantworten (siehe `account-access`) und unter `/accept-invitation` und `/datenschutz` statische Seiten ohne Script liefern. Alle anderen Pfade MUST er mit 404 beantworten. Jede Antwort MUST `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer` und `Content-Security-Policy: default-src 'none'; frame-ancestors 'none'` tragen.

#### Scenario: Startseite
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Client `GET /` aufruft
- **THEN** antwortet der Edge mit 404 und der CSP `default-src 'none'; frame-ancestors 'none'`

#### Scenario: API-Aufruf
- **GIVEN** Edge und API laufen
- **WHEN** die iOS-App `GET /api/v1/auth/session` aufruft
- **THEN** leitet der Edge den Request an die API weiter und gibt deren Antwort zurück

#### Scenario: Health-Prüfung
- **GIVEN** Edge und API laufen
- **WHEN** der Betreiber `GET /health/ready` über den Edge aufruft
- **THEN** liefert der Edge die Antwort der API

#### Scenario: Einladungsseite ohne App
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /accept-invitation?token=geheim` aufruft
- **THEN** antwortet der Edge mit 200, `text/html` und der CSP `default-src 'none'; frame-ancestors 'none'`, die Seite nennt die Gainer-App und enthält `geheim` nicht

### Requirement: Private Kernreise in der iOS-App

Die App MUST Zugang, Einladungsannahme, berechtigte Kontooperator-Funktionen, Körperziel und Check-ins, Übungskatalog, Pläne und Rhythmus, Krafttraining und Cardio, Ernährung mit Gerichten, Tagesvorlagen, Zielen, Suche, Barcode und Etikett sowie Statistik anbieten. Historische Trainings DÜRFEN durch spätere Änderungen an Plänen oder Übungen nicht verändert werden. Onlinepflichtige Funktionen MUST offline einen erklärten Zustand mit Retry statt erfundener Ergebnisse anzeigen.

#### Scenario: Plan nach dem Training ändern
- **GIVEN** ein aus dem Plan „Push“ gestartetes und beendetes Training
- **WHEN** der Nutzer den Plan „Push“ danach bearbeitet
- **THEN** zeigt das Training im Tagebuch weiterhin seine eigenen Übungen und Sätze

#### Scenario: Etikett-Scan ohne Verbindung
- **GIVEN** lokale Trackingdaten und keine Netzwerkverbindung
- **WHEN** der Nutzer ein Nährwertetikett scannen will
- **THEN** bleiben lokale Trackingfunktionen nutzbar und der Scan wird als online erforderlich mit Retry angezeigt

### Requirement: Check-in über Widget und Kurzbefehl

„Check-in öffnen“ aus Widget oder Kurzbefehl SHALL das Formular von heute öffnen, wenn heute noch kein Check-in gesichert ist und kein anderes Sheet offen ist, sonst nur den Check-in-Tab; gespeichert wird erst mit „Sichern“. Beim Kaltstart wartet der Einstieg auf das erste Laden und gilt genau einmal.

#### Scenario: Morgens über das Widget wiegen
- **GIVEN** heute gibt es noch keinen Check-in
- **WHEN** der Nutzer das Widget „Check-in öffnen“ tippt
- **THEN** öffnet die App das Check-in-Formular von heute, ohne etwas zu speichern

#### Scenario: Check-in schon erfasst
- **GIVEN** heute ist bereits ein Check-in gesichert
- **WHEN** der Nutzer den Kurzbefehl „Check-in öffnen“ ausführt
- **THEN** öffnet sich nur der Check-in-Tab

### Requirement: Xcode-Version für App Store Connect

Simulator-Build, signierter Build und TestFlight-Upload MUST mit einer festgelegten Xcode-Version laufen, deren iOS-SDK App Store Connect für Uploads verlangt; derzeit Xcode 27.1 mit iOS-27-SDK auf dem GitHub-Runner `xcode-27`. Alle macOS-Jobs MUST dasselbe Runner-Image nutzen.

#### Scenario: Pull Request baut mit iOS-27-SDK
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Job „iOS Simulator build“ läuft
- **THEN** wählt er die in `toolchain.json` festgelegte Xcode-Version 27.1 auf dem Runner `xcode-27` und listet das SDK `iphoneos27.1`

#### Scenario: Festgelegtes Xcode fehlt
- **GIVEN** das Runner-Image enthält die festgelegte Xcode-Version nicht
- **WHEN** ein macOS-Job Xcode auswählt
- **THEN** bricht der Job mit einem Fehler ab, statt mit einer anderen Xcode-Version zu bauen

#### Scenario: TestFlight-Upload ohne SDK-Warnung
- **GIVEN** ein manueller TestFlight-Lauf von `main`
- **WHEN** der Build hochgeladen wird
- **THEN** ist er mit dem iOS-27-SDK gebaut und App Store Connect meldet kein ITMS-90725

### Requirement: Was ist neu nach einem App-Update
Enthält der Build Release Notes, SHALL die App nach einem Update das Sheet „Neu in Gainer X.Y.Z“ mit den Abschnitten und Punkten genau einmal zeigen, sobald die Shell sichtbar ist. Die gesehene Version SHALL pro Installation gespeichert werden, bei jedem Schließen. Nach Neuinstallation mit Anmeldung SHALL sie still gespeichert werden. Während einer offenen Einladung SHALL das Sheet warten.

#### Scenario: Update mit gespeicherter älterer Version
- **GIVEN** gespeichert ist `0.2.0` und der Build enthält Notes für `0.3.0`
- **WHEN** die App mit angemeldetem Konto startet
- **THEN** erscheint das Sheet „Neu in Gainer 0.3.0“ mit den Abschnitten, und nach „Weiter“, Wischen, X oder Tippen auf den Hintergrund ist `0.3.0` gespeichert

#### Scenario: Update von einer Version ohne diese Funktion
- **GIVEN** nichts ist gespeichert und beim App-Start wird ein Konto wiederhergestellt (online oder offline)
- **WHEN** die Shell sichtbar wird
- **THEN** erscheint das Sheet

#### Scenario: Neuinstallation
- **GIVEN** nichts ist gespeichert und der Nutzer meldet sich in dieser Sitzung neu an
- **WHEN** die Shell sichtbar wird
- **THEN** erscheint kein Sheet, und die Notes-Version wird gespeichert

#### Scenario: Keine Notes oder bereits gesehen
- **GIVEN** der Build enthält keine oder ungültige Notes, oder die gespeicherte Version ist gleich oder neuer
- **WHEN** die App startet
- **THEN** erscheint kein Sheet, und bei fehlenden Notes wird nichts gespeichert

#### Scenario: App beendet bei offenem Sheet
- **GIVEN** das Sheet ist offen und noch nicht geschlossen
- **WHEN** die App beendet und neu gestartet wird
- **THEN** erscheint das Sheet erneut

#### Scenario: Einladung offen
- **GIVEN** ein Einladungslink wartet oder der Einladungsdialog ist sichtbar
- **WHEN** das Sheet erscheinen würde
- **THEN** wartet es, bis keine Einladung mehr offen ist, und erscheint nie gleichzeitig mit dem Einladungsdialog

#### Scenario: Kontowechsel
- **GIVEN** das Sheet wurde für `0.3.0` geschlossen
- **WHEN** sich der Nutzer abmeldet und mit einem anderen Konto anmeldet
- **THEN** erscheint es nicht erneut

#### Scenario: Barrierefreiheit und große Schrift
- **GIVEN** VoiceOver ist aktiv oder die größte Textgröße eingestellt
- **WHEN** das Sheet erscheint
- **THEN** sind Titel und Abschnittstitel Überschriften, jeder Punkt ist ein eigenes Element ohne Aufzählungszeichen, der Inhalt scrollt ohne Abschneiden, und „Weiter“ bleibt erreichbar

### Requirement: Datenschutzerklärung am Edge

Der Edge SHALL unter `/datenschutz` eine deutsche Datenschutzerklärung als `text/html; charset=utf-8` ohne Script liefern. Verantwortlicher, Kontakt-Mail, Hosting und Übermittlungen MUST er aus `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL`, `GAINER_PRIVACY_HOSTING` und `GAINER_PRIVACY_TRANSFERS` einsetzen, ungesetzt als `[nicht konfiguriert]`; das Repository MUST keine dieser Angaben enthalten. Jede Aussage der Seite MUST dem Code entsprechen.

#### Scenario: Seite ohne Betreiberangaben
- **GIVEN** der Edge-Container läuft ohne die vier Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** antwortet der Edge mit 200, `text/html; charset=utf-8` und der CSP `default-src 'none'; frame-ancestors 'none'`
- **AND** die Seite nennt OpenAI, enthält kein `<script` und zeigt `[nicht konfiguriert]` für Verantwortlichen, Kontakt, Hosting und Übermittlungen

#### Scenario: Seite mit Betreiberangaben
- **GIVEN** der Edge-Container läuft mit gesetzten Werten für die vier Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite genau diese Werte statt `[nicht konfiguriert]`

### Requirement: Datenschutzseite nennt ihren Stand

Die Seite `/datenschutz` MUST „Stand: <Tag>. <Monat> <Jahr>“ mit dem Datum der letzten inhaltlichen Änderung ihres Textes nennen.

#### Scenario: Stand nach den Nutzungssummen
- **GIVEN** der Text wurde zuletzt am 27. Dezember 2026 inhaltlich geändert
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** zeigt die Seite „Stand: 27. Dezember 2026“

### Requirement: Datenschutz unter Mehr

Die App SHALL unter „Mehr“ in der Gruppe „Rechtliches“ die Zeile „Datenschutz“ zeigen; ein Tipp MUST die Unterseite „Datenschutz“ öffnen. Deren Zeile „Datenschutzerklärung“ MUST `MobileAppConfiguration.privacyPolicyUri` über `openExternalUrl` in einem Safari-View-Controller öffnen; die Gruppe „KI-Auswertung“ MUST den KI-Schalter mit einem auch bei Textgröße 2 lesbaren Fußtext zeigen. Die native Seite MUST nur `https` öffnen; Fehler erscheinen als Hinweis ohne Absturz.

#### Scenario: Datenschutz öffnen
- **GIVEN** die App ist mit dem API-Ursprung `https://api.gainer.example` konfiguriert
- **WHEN** der Nutzer unter „Mehr“ auf „Datenschutz“ und dann auf „Datenschutzerklärung“ tippt
- **THEN** öffnet die App `https://api.gainer.example/datenschutz`

#### Scenario: Öffnen schlägt fehl
- **GIVEN** die native Seite lehnt die URL ab oder kann sie nicht zeigen
- **WHEN** der Nutzer auf „Datenschutzerklärung“ tippt
- **THEN** zeigt die App einen Fehlerhinweis und bleibt bedienbar

#### Scenario: Kein https
- **WHEN** `openExternalUrl` eine URL mit dem Schema `http` erhält
- **THEN** lehnt die native Seite sie ab und öffnet nichts

#### Scenario: KI-Schalter auf der Unterseite
- **GIVEN** der Nutzer hat der KI-Auswertung zugestimmt
- **WHEN** er „Mehr → Datenschutz“ öffnet
- **THEN** zeigt die Gruppe „KI-Auswertung“ den Schalter „Fotos und Texte an OpenAI senden“ eingeschaltet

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

### Requirement: Datenschutzseite nennt die KI-Zustimmung

Der Abschnitt zu OpenAI auf `/datenschutz` MUST nennen, dass die App vor der ersten Nutzung nach der Zustimmung fragt und sie unter „Mehr → Datenschutz“ widerrufen werden kann.

#### Scenario: Zustimmung und Widerruf genannt
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite den Satz „Vor der ersten Nutzung fragt die App nach deiner Zustimmung; du kannst sie unter Mehr → Datenschutz widerrufen.“

### Requirement: Datenschutzseite nennt Trainingsscreenshots

Der Abschnitt zu OpenAI auf `/datenschutz` MUST den Screenshot-Import nennen: Gesendet werden nur die gewählten Bilder, Gainer speichert sie nicht, und die geprüften Pläne und Trainings werden wie andere Einträge gespeichert.

#### Scenario: Seite lesen
- **GIVEN** ein Nutzer will Trainings aus Screenshots übernehmen
- **WHEN** er `/datenschutz` öffnet
- **THEN** nennt der Abschnitt zu OpenAI die Übernahme von Trainings aus Screenshots, was gesendet wird und dass Gainer die Bilder nicht speichert

### Requirement: Pflichtangaben der Datenschutzseite

Die Seite `/datenschutz` MUST die Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“, „Wie lange Gainer Daten speichert“, „Empfänger und Drittländer“ und „Pflicht zur Angabe und automatisierte Entscheidungen“ enthalten. Sie MUST je Empfänger Zweck und Datenart nennen und die Aufbewahrung der Backups als Regel mit der Folge „bis zu 12 Monate“ beschreiben. Für Gesundheitsdaten MUST sie die ausdrückliche Einwilligung nach Art. 9 Abs. 2 lit. a nennen.

#### Scenario: Rechtsgrundlagen und Widerruf
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite Art. 6 Abs. 1 lit. b für Konto und Abgleich, lit. f mit dem Interesse „Schutz vor Missbrauch und Überlastung“ für die Begrenzung der Anfragen und lit. a für die KI-Funktionen
- **AND** sie nennt für Gesundheitsdaten die ausdrückliche Einwilligung nach Art. 9 Abs. 2 lit. a
- **AND** sie enthält „Du kannst eine Einwilligung jederzeit für die Zukunft widerrufen.“ und den Weg Mehr → Datenschutz

#### Scenario: Speicherdauer ohne Höchstfrist
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite die Speicherung bis zur Löschung des Kontos, das Markieren gelöschter Trainings und die Backup-Regel mit 7 täglichen, 5 wöchentlichen und 12 monatlichen Ständen
- **AND** sie sagt, dass Backups gelöschte Daten noch bis zu 12 Monate enthalten

#### Scenario: Pflicht zur Angabe und automatisierte Entscheidungen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass es ohne E-Mail-Adresse kein Konto gibt, die übrigen Angaben freiwillig sind und Gainer keine ausschließlich automatisierte Entscheidung mit rechtlicher oder ähnlich erheblicher Wirkung trifft

#### Scenario: Gespeicherte KI-Zustimmung genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Liste der gespeicherten Daten die KI-Zustimmung und die Einwilligung in Gesundheitsdaten mit Fassung und Zeitpunkt

### Requirement: Keine überschießenden Aussagen auf der Datenschutzseite

Die Seite `/datenschutz` MUST NOT sagen, dass Apple-Health-Daten nicht an Dritte gehen oder dass Profil, Check-ins und Apple-Health-Daten bei OpenAI nicht mitgehen. Aussagen zu IP-Adressen und Zugriffsprotokollen MUST sie auf die Gainer-Dienste begrenzen. Sie MUST nennen, dass Suchbegriffe und Barcodes über den Gainer-Server an Open Food Facts gehen. Sie MUST NOT „kein Profiling“ enthalten.

#### Scenario: Alte Sätze ersetzt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite weder „nicht an Dritte weitergegeben“ noch „gehen nicht mit“ noch „Gainer speichert keine IP-Adressen“
- **AND** sie sagt, dass ein über MCP verbundener KI-Assistent auch aus Apple Health übernommene Werte abrufen kann

#### Scenario: Selbst eingegebene Inhalte bei OpenAI
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass Gainer Profil, Check-ins und Apple-Health-Daten nicht automatisch anhängt und Inhalte aus eigenem Text oder Foto mit der Eingabe übertragen werden

### Requirement: Datenschutz vor der Anmeldung

Der Anmelde- und Einladungsbildschirm SHALL unten den Verweis „Datenschutz“ zeigen. Ein Tipp MUST `MobileAppConfiguration.privacyPolicyUri` über `openExternalUrl` öffnen; ein Fehler erscheint als Hinweis ohne Absturz. Der Verweis MUST auch bei Textgröße 2 und eingeblendeter Tastatur erreichbar sein und darf keine Eingabefelder überdecken.

#### Scenario: Datenschutz vor der Anmeldung öffnen
- **GIVEN** die App ist mit dem API-Ursprung `https://api.gainer.example` konfiguriert und niemand ist angemeldet
- **WHEN** der Nutzer auf dem Anmeldebildschirm auf „Datenschutz“ tippt
- **THEN** öffnet die App `https://api.gainer.example/datenschutz`

#### Scenario: Auch beim Annehmen einer Einladung
- **GIVEN** der Bildschirm zeigt „Einladung annehmen“
- **WHEN** der Nutzer auf „Datenschutz“ tippt
- **THEN** öffnet die App die Datenschutzerklärung

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2
- **WHEN** der Anmeldebildschirm erscheint
- **THEN** ist „Datenschutz“ durch Scrollen erreichbar und überdeckt keine Eingabefelder

### Requirement: Datenschutzseite nennt die Kontolöschung

Der Abschnitt „Wie lange Gainer Daten speichert“ auf `/datenschutz` MUST nennen, dass der Betreiber ein Konto auf Anfrage per E-Mail löscht, Backups die Daten noch bis zu 12 Monate enthalten, die Löschung nach einer Wiederherstellung erneut ausgeführt wird und die Konto-GUID bis zu 90 Tage bleibt, damit Geräte ihre Kopie löschen.

#### Scenario: Löschung beschrieben
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Sicherungen enthalten deine Daten danach noch bis zu 12 Monate.“ und „Nach einer Wiederherstellung aus einer Sicherung führt der Betreiber die Löschung erneut aus.“
- **AND** sie nennt die Konto-GUID mit „bis zu 90 Tage“ und sagt nicht mehr „in der App ist das noch nicht möglich“

### Requirement: Datenschutzseite nennt die Gesundheits-Einwilligung

Der Abschnitt „Einwilligung und Widerruf“ auf `/datenschutz` MUST nennen, dass die App vor der Nutzung nach der ausdrücklichen Einwilligung in die Verarbeitung von Gesundheitsdaten fragt, dass ein Widerruf das Konto sperrt und der Betreiber es danach löscht, und dass Gainer nur für Volljährige ist.

#### Scenario: Einwilligung, Widerruf und Volljährigkeit genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Gainer ist nur für Volljährige.“ und „Widerrufst du sie, sperrt Gainer dein Konto sofort, und der Betreiber löscht es.“

### Requirement: Watch-App im Build

Die iOS-App SHALL die Gainer-Watch-App (watchOS 10+) als eingebettete Companion-App mit der Bundle-ID `<App-ID>.watchkitapp` enthalten. Der Simulator-Build der CI MUST die Watch-App mitbauen und prüfen, dass sie eingebettet ist. Die Watch-App MUST ein eigenes Privacy Manifest (Gesundheit, Fitness und genauer Standort für die App-Funktion, kein Tracking) und Health-Texte haben.

#### Scenario: Pull Request mit Watch-App
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Simulator-Build läuft
- **THEN** enthält `Runner.app/Watch/GainerWatch.app` eine `Info.plist` mit `WKApplication`, und der Build scheitert, wenn sie fehlt

### Requirement: Watch-Profil im Signier-Job

Der Signier-Job MUST ein drittes Provisioning-Profil aus `IOS_WATCH_PROVISIONING_PROFILE_BASE64` verlangen und wie das Widget-Profil auf Team und Bundle-ID prüfen, zusätzlich auf HealthKit. Eine gesetzte Variable `IOS_WATCH_BUNDLE_ID` MUST der App-ID plus `.watchkitapp` entsprechen.

#### Scenario: Watch-Profil fehlt
- **GIVEN** das Environment `ios-beta` ohne `IOS_WATCH_PROVISIONING_PROFILE_BASE64`
- **WHEN** der Signier-Job läuft
- **THEN** bricht er vor dem Build mit dem Namen des fehlenden Secrets ab

#### Scenario: Falsches Watch-Profil
- **GIVEN** ein Watch-Profil für eine andere Bundle-ID oder ohne HealthKit
- **WHEN** der Signier-Job die Profile prüft
- **THEN** bricht er mit „Watch provisioning profile …“ ab

### Requirement: Keine doppelten Builds und Prüfungen in der iOS-CI

Der Job „iOS Simulator build“ MUST App, Erweiterungen und Testbundle einmal bauen. Der Job „iOS Simulator XCTest“ MUST den Simulator auf einem eigenen Runner booten, während gebaut wird, und die gebauten Produkte ohne erneuten Build ausführen. Der signierte Build MUST auf beide Jobs, Flutter-Checks und Flutter-Tests desselben Commits warten und MUST deren Prüfungen nicht wiederholen.

#### Scenario: XCTests ohne zweiten Build
- **GIVEN** der Job „iOS Simulator build“ hat App, Erweiterungen und Testbundle gebaut und hochgeladen
- **WHEN** die XCTests auf dem gebooteten Simulator laufen
- **THEN** nutzen sie die gebauten Produkte mit `test-without-building`
- **AND** fehlt das Testbundle, scheitert der Schritt mit dem Hinweis, zuerst den Build auszuführen

#### Scenario: Gescheiterter Build beendet den XCTest-Job
- **GIVEN** der Job „iOS Simulator XCTest“ wartet auf den Build desselben Laufs
- **WHEN** der Job „iOS Simulator build“ fehlschlägt oder abgebrochen wird
- **THEN** scheitert der XCTest-Job sofort, ohne bis zum Timeout zu warten

#### Scenario: Signierter Build ohne wiederholte Prüfungen
- **GIVEN** ein Upload nach TestFlight von `main`
- **WHEN** Flutter-Checks, Flutter-Tests, Simulator-Build und XCTest desselben Commits erfolgreich waren
- **THEN** löst der Signier-Job nur die gesperrten Pakete auf, baut, signiert und lädt hoch, ohne Format, Analyse oder Tests erneut auszuführen
- **AND** scheitert einer dieser Jobs, startet der Signier-Job nicht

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

### Requirement: Standort in Info.plist

Die `Info.plist` des Runners MUST `NSLocationWhenInUseUsageDescription` „Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, für Karte, Distanz, Tempo und Splits.“ und in `UIBackgroundModes` zusätzlich `location` enthalten; `NSHealthUpdateUsageDescription` MUST Strecken nennen. Eine Freigabe „Immer“ MUST NOT angefragt werden.

#### Scenario: Info.plist
- **WHEN** `apps/mobile/ios/Runner/Info.plist` gelesen wird
- **THEN** enthält sie den Standorttext, `UIBackgroundModes` mit `bluetooth-central`, `audio` und `location` und keinen Schlüssel `NSLocationAlwaysAndWhenInUseUsageDescription`

### Requirement: Datenschutzseite nennt Standort und Strecken

Die Seite `/datenschutz` MUST Strecken von Outdoor-Einheiten als gespeicherte Daten mit Rechtsgrundlage Art. 6 Abs. 1 lit. b nennen, einen Abschnitt „Standort“ nach „Apple Watch“ haben (nur zwischen Start und Ende, auch bei gesperrtem Bildschirm, gelöscht mit der Einheit, Weitergabe an Apple Health, Strava und MCP), Apple (Karten) als Empfänger und die Strecke beim Strava-Export nennen.

#### Scenario: Standortabschnitt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite den Abschnitt „Standort“ nach „Apple Watch“, nennt „Strecken von Outdoor-Einheiten“ unter den gespeicherten Daten mit Art. 6 Abs. 1 lit. b und unter den Empfängern Apple (Karten) mit dem angezeigten Kartenausschnitt

### Requirement: Datenschutzseite nennt Puls und Energie geteilter Trainings

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass die Seite eines Trainings oder Tages die Energie mit ihrer Herkunft und den Satzabstand zeigt, Puls über das Training und je Satz samt Namen des Pulssensors nur, wenn das Training Pulsdaten hat und der Nutzer „Puls“ eingeschaltet lässt, und dass geschätzte Energie nur zusammen mit dem Körpergewicht erscheint. Er MUST NOT mehr nennen, dass sich aus einer geschätzten Energie das Körpergewicht ungefähr zurückrechnen lässt.

#### Scenario: Puls und Energie genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ Energie und Satzabstand, Puls und Sensorname nur mit dem Schalter „Puls“ sowie „Geschätzte Energie erscheint nur zusammen mit dem Körpergewicht.“
- **AND** die Seite enthält „ungefähr zurückrechnen“ nicht

### Requirement: Datenschutzseite nennt geteilte Cardio-Einheiten

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass eine geteilte Cardio-Einheit Kopfwerte, Splits, Höhenprofil, Bestzeiten und gemessene oder eingetragene Energie zeigt, mit Strecke deren Verlauf als Linie ohne Karte und ohne die Bereiche bis 200 m um Start und Ziel, Puls nur mit dem Schalter „Puls“, und dass dafür kein Kartendienst und kein neuer Empfänger Daten erhält.

#### Scenario: Cardio genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ die geteilte Cardio-Einheit mit gemessener oder eingetragener Energie, die auf 200 m verdeckten Bereiche um Start und Ziel, Puls nur mit Schalter und dass kein Kartendienst beteiligt ist

### Requirement: Datenschutzseite nennt geteilte Strecken nach dem Löschen

Der Abschnitt „Standort“ der Seite `/datenschutz` MUST nennen, dass eine geteilte Seite die verdeckte Strecke einer Einheit auch nach deren Löschen zeigt, bis der Link beendet ist oder abläuft.

#### Scenario: Gelöschte Einheit mit geteiltem Link
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Standort“, dass die geteilte Seite die verdeckte Strecke auch nach dem Löschen der Einheit bis zum Beenden oder Ablauf des Links zeigt

### Requirement: Datenschutzseite nennt Betriebsprotokolle

Der Abschnitt „Wie lange Gainer Daten speichert“ auf `/datenschutz` MUST Betriebsprotokolle nennen: Betriebsmeldungen, Warnungen, Fehler und je Anfrage Methode, Pfadvorlage, Status und Dauer ohne die IP-Adresse der Anfrage, eine mögliche Konto-ID und die Begrenzung auf dem Server. Die Aussage zum Zugriffsprotokoll MUST auf Protokolle mit IP-Adressen begrenzt sein.

#### Scenario: Betriebsprotokolle genannt

- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Betriebsprotokolle“, „Betriebsmeldungen“, „ohne die IP-Adresse der Anfrage“ und „Konto-ID“
- **AND** sie enthält „kein Zugriffsprotokoll mit IP-Adressen“

### Requirement: Datenschutzseite nennt Auswertung und Frist der Betriebsprotokolle

Die Seite `/datenschutz` MUST nennen, dass der Betreiber Betriebsprotokolle auf eigenen Geräten über ein privates Netz auswertet, sie dort nach spätestens 8 Tagen löscht und an keinen Dritten gibt, und dass Einträge mit Konto-ID eine Kontolöschung bis dahin überdauern.

#### Scenario: Frist und Kontolöschung

- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „nach spätestens 8 Tagen“ und „Betriebsprotokolle mit dieser Kennung werden nach den Regeln oben gelöscht.“

### Requirement: Rechtsgrundlage der Betriebsprotokolle

Der Abschnitt „Rechtsgrundlagen“ auf `/datenschutz` MUST für Betriebsprotokolle Art. 6 Abs. 1 lit. f DSGVO mit dem Interesse „sicherer und stabiler Betrieb und die Suche nach Fehlern“ und das Widerspruchsrecht nennen. Aussagen zur Kontolöschung MUST sich auf die Gainer-Datenbank beziehen.

#### Scenario: Rechtsgrundlage und Löschumfang

- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält „Rechtsgrundlagen“ einen Punkt „Betriebsprotokolle: Art. 6 Abs. 1 lit. f DSGVO“
- **AND** die Seite enthält „mit allen Daten aus der Gainer-Datenbank“ und nicht mehr „mit allen Daten auf dem Gainer-Server“

### Requirement: Datenschutzseite nennt Nutzungssummen

Die Seite `/datenschutz` MUST nennen, dass die API alle 15 Minuten Summen zu Konten, aktiven Konten und genutzten Funktionen ins Betriebsprotokoll schreibt und dass diese weder Konto-ID noch eingetragene Werte enthalten. Die Rechtsgrundlage der Betriebsprotokolle MUST die Weiterentwicklung von Gainer als weiteres Interesse nennen.

#### Scenario: Summen und Zweck genannt

- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Diese Summen enthalten weder Konto-ID noch eingetragene Werte.“ und „welche Funktionen genutzt werden, um Gainer weiterzuentwickeln“

### Requirement: Standort in der Info.plist der Watch-App

Die `Info.plist` der Watch-App MUST `NSLocationWhenInUseUsageDescription` „Gainer zeichnet während einer Outdoor-Einheit auf der Uhr deine Strecke auf, für Distanz, Tempo und Splits.“ und `UIBackgroundModes` mit `location` neben `WKBackgroundModes` `workout-processing` enthalten. Eine Freigabe „Immer“ MUST NOT angefragt werden.

#### Scenario: Info.plist der Uhr
- **WHEN** `apps/mobile/ios/GainerWatch/Info.plist` gelesen wird
- **THEN** enthält sie den Standorttext, `UIBackgroundModes` mit `location`, `WKBackgroundModes` mit `workout-processing` und keinen Schlüssel `NSLocationAlwaysAndWhenInUseUsageDescription`

### Requirement: Datenschutzseite nennt Aufzeichnung auf der Uhr

Der Abschnitt „Apple Watch“ auf `/datenschutz` MUST nennen, dass die Uhr bei einer auf ihr gestarteten Outdoor-Einheit den genauen Standort nur zwischen Start und Ende liest, die Einheit mit Strecke, Puls und Energie bis zur Bestätigung durch das iPhone speichert, sie dorthin überträgt und danach löscht, und dass sie kein eigenes Training in Apple Health anlegt.

#### Scenario: Abschnitt Apple Watch
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält der Abschnitt „Apple Watch“ den Satz „Startest du eine Outdoor-Einheit auf der Uhr, liest sie deinen genauen Standort nur zwischen Start und Ende.“ und nennt Speichern bis zur Bestätigung durch das iPhone und das anschließende Löschen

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

### Requirement: Mitteilung öffnet den passenden Bereich

Tippt der Nutzer auf eine Erinnerung, SHALL die App nach Prüfung der Sitzung Training, das Check-in-Formular von heute, die Übersicht von heute oder darüber den Jahresrückblick öffnen und dabei nichts speichern. Ein laufendes Training MUST aktiv bleiben.

#### Scenario: Wochenrückschau antippen
- **GIVEN** ein angemeldetes Konto und eine zugestellte Erinnerung an die Wochenrückschau
- **WHEN** der Nutzer sie bei beendeter oder geöffneter App antippt
- **THEN** schließen sich offene Vollbilder und die Übersicht zeigt heute

#### Scenario: Jahresrückblick antippen
- **GIVEN** ein angemeldetes Konto, ein laufendes Training und die zugestellte Mitteilung „Dein 2026 ist fertig“
- **WHEN** der Nutzer sie bei beendeter oder geöffneter App antippt
- **THEN** öffnet sich der Rückblick über der Übersicht von heute, und das Training läuft weiter

#### Scenario: Ohne Sitzung
- **GIVEN** kein Konto ist angemeldet
- **WHEN** der Nutzer eine noch sichtbare Erinnerung antippt
- **THEN** erscheint der normale Zugang und es werden keine Daten gezeigt

### Requirement: Datenschutzseite nennt Erholungswerte

`/datenschutz` MUST Schlaf, Ruhepuls und HRV aus Apple Health als gespeicherte Daten nennen, den Ruhepuls als gelesenen Typ und als Zweck den Vergleich mit dem eigenen Schnitt und die Trainingsempfehlung.

#### Scenario: Erholungswerte genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Erholung aus Apple Health: Schlaf, Ruhepuls und HRV“ und nennt den Ruhepuls unter „Gelesen“

### Requirement: Pause im Widget Heute

An Pausentagen ohne offenes, laufendes oder abgeschlossenes Training SHALL das Widget „Heute“ in jedem Modus „Pause“ als Plan des Tages zeigen. Durch Verschieben frei gewordene Tage MUST „Ruhetag“ heißen. Kalorien, Protein und Wochenfortschritt bleiben unverändert.

#### Scenario: Pause endet ohne geöffnete App
- **GIVEN** eine Pause bis heute, und morgen ist „Beine“ geplant
- **WHEN** das Widget nach Mitternacht ohne geöffnete App neu lädt
- **THEN** zeigt es „Beine“ statt „Pause“

### Requirement: Datenschutzseite nennt Körpermaße

`/datenschutz` und der Einwilligungsbildschirm SHALL Körpermaße unter den gespeicherten Gesundheitsdaten nennen. Die Datenschutzseite MUST die erfassten Maße aufzählen und sagen, dass Gainer sie nur auf Eingabe speichert und die Taille auch aus Apple Health übernimmt.

#### Scenario: Körpermaße auf der Datenschutzseite
- **WHEN** jemand `/datenschutz` öffnet
- **THEN** stehen Umfang von Taille, Hüfte, Brust, Oberarmen und Oberschenkeln unter „Welche Daten Gainer speichert“ und Körpermaße bei der Rechtsgrundlage für Gesundheitsdaten

### Requirement: Apple-Health-Daten in SECURITY und README

`SECURITY.md` und `README.md` SHALL alle Datenarten nennen, die Gainer aus Apple Health übernimmt, darunter Gewicht, Körperfett, fettfreie Masse und Taille. Workouts samt ihren Messwerten zählen als eine Datenart.

#### Scenario: Übernommene Körperwerte prüfen
- **GIVEN** Gainer übernimmt Gewicht, Körperfett, fettfreie Masse und Taille aus Apple Health
- **WHEN** ein Leser in `SECURITY.md` die aus Apple Health übernommenen Daten und in `README.md` den Abschnitt „Check-in und Fortschritt“ liest
- **THEN** findet er an beiden Stellen alle vier Werte

### Requirement: Datenschutzseite nennt Fortschrittsfotos

Die Datenschutzseite SHALL sagen, dass Fortschrittsfotos freiwillig sind, nur auf dem iPhone und im eigenen iPhone-Backup liegen, nicht an Gainer oder Dritte gehen, nicht im Datenexport stehen und sich in der App löschen lassen. Sie MUST Apple als Anbieter eines iCloud-Backups und die Grenzen der Löschung mit dem Konto nennen, auch bei einem gesperrten Konto.

#### Scenario: Abschnitt lesen
- **GIVEN** ein Nutzer öffnet `/datenschutz`
- **WHEN** er „Fortschrittsfotos“ liest
- **THEN** erfährt er Speicherort, Backup und wie er die Fotos löscht

#### Scenario: Gesperrtes Konto
- **GIVEN** ein Nutzer will seine Einwilligung widerrufen
- **WHEN** er „Fortschrittsfotos“ liest
- **THEN** erfährt er, dass die Fotos bei einem gesperrten Konto auf dem iPhone bleiben, wann die App sie entfernt und wie er sie früher entfernt

### Requirement: Datenschutzseite grenzt Serverdaten ab

Die Angaben der Datenschutzseite zu Hosting-Anbieter und Backup-Speicher SHALL sich nur auf die Daten auf dem Gainer-Server beziehen. Sie MUST NOT sagen, dass dort alle gespeicherten Daten liegen, denn Fortschrittsfotos liegen nur auf dem iPhone.

#### Scenario: Empfänger lesen
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt „Empfänger und Drittländer“ bei Hosting und Backups die Daten auf dem Gainer-Server, und die Seite enthält weder „alle gespeicherten Daten“ noch „aller gespeicherten Daten“

### Requirement: Kamera-Hinweis nennt Fortschrittsfotos

Der Systemtext zur Kamera-Freigabe SHALL Barcode, Lebensmittelfoto und Fortschrittsfoto nennen.

#### Scenario: Erste Aufnahme
- **GIVEN** die Kamera ist noch nicht freigegeben
- **WHEN** der Nutzer „Foto aufnehmen“ wählt
- **THEN** nennt die Systemfrage Fortschrittsfotos als Zweck
