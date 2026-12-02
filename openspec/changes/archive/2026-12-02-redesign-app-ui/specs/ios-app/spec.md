## ADDED Requirements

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

## MODIFIED Requirements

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
