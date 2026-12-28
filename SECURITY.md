# Sicherheitsrichtlinie

Gainer verarbeitet Trainings-, Ernährungs- und Körperdaten. Sicherheitslücken nehmen wir deshalb ernst.

## Unterstützte Versionen

Unterstützt wird nur der aktuelle Stand von `main` und die daraus ausgelieferte App (TestFlight) samt Backend. Ältere Builds erhalten keine Korrekturen.

## Lücke melden

**Bitte keine öffentlichen Issues, Pull Requests oder Diskussionen für Sicherheitslücken.**

Melde Lücken vertraulich über [GitHub Private Vulnerability Reporting](https://github.com/PlaySkyHD/Gainer/security/advisories/new) („Security“ → „Report a vulnerability“).

Hilfreich sind:

- betroffene Komponente (iOS-App, Backend-API, Sync, Deployment)
- Beschreibung und mögliche Auswirkung, zum Beispiel Zugriff auf Daten anderer Nutzer
- Schritte zum Nachstellen oder ein Proof of Concept
- Version, Commit oder Build-Nummer

Nutze für Tests nur eigene Konten und eigene Daten. Greife nicht auf Daten anderer Nutzer zu, verändere oder lösche sie nicht und beeinträchtige den Betrieb nicht (keine Last- oder DoS-Tests).

## Ablauf

- Eingangsbestätigung innerhalb von 7 Tagen
- erste Einschätzung innerhalb von 14 Tagen
- Korrektur je nach Schwere so schnell wie möglich; danach veröffentlichen wir auf Wunsch ein Security Advisory mit Nennung der meldenden Person

## Besonders relevant

- Nutzerisolation: Jeder Nutzer darf nur seine eigenen Daten sehen und ändern; einzige Ausnahme sind Teilen-Links, die er selbst veröffentlicht
- Teilen-Links: Der Nutzer veröffentlicht bewusst eine Nur-Lese-Momentaufnahme eines eigenen Trainings, Tages, einer Woche, eines Monats oder einer Cardio-Einheit unter `/s/<token>`, ohne Anmeldung lesbar. Das Token hat 128 Bit Zufall, liegt nur als SHA-256-Hash in der Datenbank und erscheint weder in Logs und Traces noch in Fehlermeldungen; der Reverse Proxy protokolliert `/s/*` nicht. Unbekannte, abgelaufene und beendete Links liefern dieselbe 404-Seite. Die Seite hat eine strenge CSP, `noindex`, ein Rate Limit je IP und keine Kontodaten. Pulswerte eines Trainings (Verlauf, Werte je Satz, Name des Pulssensors) erscheinen nur, solange der Nutzer beim Erstellen „Puls“ eingeschaltet lässt; bei einer Cardio-Einheit nur, wenn er „Puls“ einschaltet. Die Strecke einer geteilten Cardio-Einheit speichert die Momentaufnahme ohne Koordinaten, nur als Meter relativ zu ihrem Rahmen und ohne alle Punkte und Verbindungen bis 200 m um Start und Ziel; der Server ruft dafür keinen Kartendienst. Links laufen nach 7 oder 30 Tagen ab oder gelten bis zum Beenden, höchstens 50 aktive je Konto; Deaktivierung, Widerruf der Einwilligung und Kontolöschung entfernen sie. Nur der Eigentümer erstellt, listet und beendet seine Links (App oder MCP mit Schreibrecht und Bestätigung); Betreiber und Admins sehen fremde Links nicht
- Authentifizierung, Einladungen und Sitzungen: Einladungslinks öffnen die App als Universal Link und tragen das Token im URL-Fragment, das kein Server erhält; die Annahme kann direkt eine Geräte-Session starten
- Rollen: Der Betreiber (`AccountOwner`) entsteht nur per Server-Befehl; Admins (`AccountOperator`) verwalten Konten, Einladungen und Adminrechte ohne Zugriff auf Fitnessdaten, mindestens ein aktiver Admin bleibt immer erhalten; sie löschen nur deaktivierte fremde Konten mit allen Daten, danach erfahren die Geräte des Kontos beim Refresh bis zu 90 Tage lang (`account_deactivated`/`account_deleted`), dass das Konto gesperrt beziehungsweise gelöscht ist; nach einer Löschung entfernen sie ihre lokale Kopie
- Feedback: Admins lesen Feedback aller Konten mit der E-Mail des Absenders und setzen seinen Status, sehen aber keine weiteren Kontodaten; das MCP-Tool `submit_feedback` ist auch bei nur lesender Verbindung erlaubt, hängt keine Nutzerdaten an und sendet erst nach Bestätigung; die Übernahme nach GitHub geschieht nur von Hand und ohne E-Mail, Konto-Id, Feedback-Id und Eingangszeit
- Einwilligung in Gesundheitsdaten: Ohne Einwilligung in die aktuelle Fassung lehnt die API jede authentifizierte Anfrage an Fachendpunkte und MCP mit `403 health_consent_required` ab; ein Widerruf oder eine Löschanfrage aus der App sperrt das eigene Konto sofort und markiert es für die Löschung durch einen Admin
- Sync-API (Mutationen, Konflikte, Idempotenz)
- Weitergabe von Daten an Drittdienste (Open Food Facts, OpenAI, Apple Health, Apple Karten, Strava)
- Standort: Das iPhone liest den genauen Standort nur zwischen Start und Ende einer Outdoor-Einheit mit eingeschalteter Streckenaufzeichnung, die Apple Watch nur zwischen Start und Ende einer auf ihr gestarteten Outdoor-Einheit. Die Strecke geht über einen eigenen Endpunkt nur zur eigenen Einheit (fremde Einheiten ergeben 404, eine gespeicherte Strecke ist unveränderlich), an Apple Health und beim Strava-Export an Strava; MCP liefert Splits und eine Zusammenfassung, Koordinaten nur mit ausdrücklichem `includeTrack`.
- Betriebsprotokolle: Optional liest Grafana Alloy auf dem Server die Logs des API-Containers (dafür braucht es die Gruppe `docker`) und schickt sie über ein privates Netz an einen Proxy des Betreibers, der nur `POST /loki/api/v1/push` mit Basic Auth annimmt. Loki lauscht nur auf Loopback, bewahrt die Logs 7 Tage auf und löscht sie nach spätestens 8 Tagen. Die API schreibt die IP-Adresse der Anfrage nicht ins Log, einzelne Einträge enthalten aber Konto-IDs (`deploy/RUNBOOK.md`, Abschnitt „Log dashboard (Loki and Grafana)“). Die Nutzungssummen, die die API alle 15 Minuten schreibt, nennen nur Anzahlen je Zeitfenster und Funktion, nie Konto oder Werte; vom Client gesendete Namen erscheinen nur, wenn der Server sie kennt
- Fortschrittsfotos: Sie liegen nur auf dem iPhone, je Konto in einem eigenen Ordner, ohne Metadaten und mit iOS-Dateischutz (nur bei entsperrtem Gerät lesbar), und sind im iPhone-Backup enthalten. Kein Server, keine KI, kein MCP-Tool und keine geteilte Seite erhält sie; meldet der Server das Konto als gelöscht, entfernt die App den Ordner
- Server-Backups: restic verschlüsselt Datenbank-Dump und Data-Protection-Keys vor dem Upload in den S3-Speicher (Backblaze B2); Schlüssel und Repository-Passwort liegen nur auf dem Server
- Aus Apple Health übernommene Daten (Gewicht, Körperfett, fettfreie Masse, Taille, Tagesschritte, aktive Energie, Schlaf, Ruhepuls und HRV je Tag, Workouts mit Puls), die nach Freigabe durch den Nutzer automatisch mit dem Server synchronisiert werden
- Apple-Watch-App: Puls, aktive Energie, Distanz und Befehle („Satz erledigt“ mit Gewicht und Wiederholungen, „Beenden“) gehen über WatchConnectivity nur an das gekoppelte iPhone. Die App behandelt sie als Daten, prüft Session- und Satz-ID gegen die laufende Einheit, prüft Gewicht und Wiederholungen wie eine Eingabe in der App, verwirft unplausible Messwerte und leitet das Konto immer aus der eigenen Sitzung ab. Umgekehrt bekommt die Uhr nur den Zustand der laufenden Einheit, etwa Vorwert und Startwerte des nächsten Satzes. Die Uhr hält eingestellte Werte nur im Arbeitsspeicher und verwirft ihr eigenes Workout. Eine auf der Uhr aufgezeichnete Outdoor-Einheit (Strecke, Puls, Energie) liegt als Datei im App-Container der Uhr, geht per `transferFile` an das gekoppelte iPhone und wird erst nach dessen Bestätigung gelöscht. Das iPhone nimmt nur Dateien mit UUID als ID an (kein Pfad aus der Eingabe), prüft Schema, Sportart, Dauer, Pausen und Strecke und legt die Einheit im angemeldeten Konto an; ohne Anmeldung wartet sie im Eingang. Inhalte und Koordinaten erscheinen in keinem Log.
- Verbundene KI-Assistenten (MCP): Schreibrecht (Ausnahme `submit_feedback`), Bestätigungen und das Nutzergedächtnis, das Assistenten mit Zustimmung des Nutzers füllen
- Secrets in Code, Logs oder Build-Artefakten
