# offline-sync Specification

## Purpose
Die App speichert Fachdaten offline-first pro Konto und synchronisiert sie über einen idempotenten, versionierten Sync-Vertrag mit dem Server. Ein Gerät ist Schreibgerät; der Wechsel läuft über eine abgesicherte Geräteübergabe oder eine bewusste Übernahme.

## Requirements

### Requirement: Atomare lokale Änderung mit Outbox

Die Anwendung MUST jede synchronisierbare Fachänderung atomar gemeinsam mit einer stabilen, nutzergebundenen Mutation-ID in einer persistenten Outbox speichern, bevor sie in der UI als gespeichert bestätigt wird.

#### Scenario: Lokales Speichern gelingt

- **GIVEN** der Nutzer ändert gültige Trackingdaten
- **WHEN** Fachänderung und Outbox-Eintrag lokal geschrieben werden können
- **THEN** werden beide gemeinsam bestätigt und die UI zeigt den neuen lokalen Stand sofort an

#### Scenario: Lokales Speichern schlägt fehl

- **GIVEN** der lokale Speicher kann die atomare Transaktion nicht abschließen
- **WHEN** der Nutzer eine Änderung bestätigt
- **THEN** werden weder Fachänderung noch Outbox-Eintrag teilweise übernommen und die UI zeigt einen Fehler mit Retry-Möglichkeit

#### Scenario: App wird nach lokaler Bestätigung beendet

- **GIVEN** eine Änderung wurde lokal bestätigt, aber noch nicht serverseitig synchronisiert
- **WHEN** die App beendet und später neu geöffnet wird
- **THEN** bleiben Fachänderung und ausstehender Outbox-Eintrag für denselben Nutzer erhalten

### Requirement: Idempotenter Upload

Der Server MUST Client-Ressourcen-IDs und Mutation-IDs akzeptieren, jede Mutation pro Nutzer höchstens einmal wirksam anwenden und bei einem identischen Retry das bereits erzielte Ergebnis bestätigen.

#### Scenario: Bestätigung geht verloren

- **GIVEN** der Server hat eine Mutation gespeichert, aber die Bestätigung erreicht das Gerät nicht
- **WHEN** das Gerät dieselbe Mutation mit derselben ID erneut sendet
- **THEN** bestätigt der Server dasselbe Ergebnis und erzeugt weder Duplikat noch zusätzliche fachliche Wirkung

#### Scenario: Gleiche Mutation-ID mit abweichendem Inhalt

- **GIVEN** eine Mutation-ID wurde bereits mit einer bestimmten Nutzlast verarbeitet
- **WHEN** dieselbe ID mit abweichendem Inhalt erneut gesendet wird
- **THEN** lehnt der Server die Anfrage als Konflikt ab und behält den gespeicherten Stand unverändert

### Requirement: Nutzergebundener Revisionsabgleich und Löschmarkierungen

Der Server SHALL Änderungen über einen je Nutzer monoton fortschreitenden Revisionscursor bereitstellen. Löschungen MUST als Löschmarkierungen übertragen werden; der Client MUST abgerufene Änderungen und den neuen Cursor atomar lokal anwenden.

#### Scenario: Änderungen seit Cursor abrufen

- **GIVEN** der Client besitzt einen zuletzt bestätigten Revisionscursor
- **WHEN** er Änderungen seit diesem Cursor abruft
- **THEN** erhält er ausschließlich neuere Änderungen des authentifizierten Nutzers mit einem fortgeschriebenen Cursor

#### Scenario: Serverseitige Löschung übernehmen

- **GIVEN** eine eigene Ressource wurde seit dem letzten Sync serverseitig gelöscht
- **WHEN** der Client die zugehörige Löschmarkierung abruft
- **THEN** entfernt oder archiviert er die lokale Ressource gemäß ihrer Fachregel und setzt den Cursor in derselben lokalen Transaktion fort

#### Scenario: Lokale Anwendung eines Batches bricht ab

- **GIVEN** ein Änderungsbatch wurde heruntergeladen
- **WHEN** nicht alle Änderungen und der Cursor atomar lokal gespeichert werden können
- **THEN** bleibt der vorherige Cursor bestehen und der vollständige Batch kann erneut abgerufen werden

### Requirement: Unterbrechung und Retry ohne Datenverlust

Die Anwendung MUST ausstehende Mutationen bei Verbindungsfehler, Timeout, App-Abbruch oder Serverfehler erhalten und später mit derselben Mutation-ID erneut versuchen. Ein permanenter fachlicher Fehler SHALL den betroffenen Eintrag sichtbar blockieren, ohne andere unabhängige Einträge zu verlieren.

#### Scenario: Netzwerk bricht während Sync ab

- **GIVEN** mehrere lokale Mutationen warten auf Synchronisation
- **WHEN** die Verbindung während der Übertragung abbricht
- **THEN** bleiben alle nicht eindeutig bestätigten Mutationen ausstehend und können idempotent erneut gesendet werden

#### Scenario: Einzelne Mutation ist ungültig

- **GIVEN** ein ausstehender Eintrag verletzt eine aktuelle fachliche Validierung
- **WHEN** der Server ihn dauerhaft ablehnt
- **THEN** kennzeichnet die Anwendung genau diesen Eintrag mit verständlichem Fehler und lässt unabhängige gültige Einträge weiter synchronisieren

#### Scenario: Antwort auf eigene Änderung geht verloren

- **GIVEN** der Server hat eine Änderung oder Löschung dieses Geräts angewendet, die Antwort ging verloren
- **WHEN** die App den zugehörigen Batch zieht
- **THEN** entsteht kein Konflikt, die App zeigt den Serverstand, und der Eintrag verlässt die Outbox

### Requirement: Übernommene Cardio-Änderungen in offenen Ansichten

Wendet die App einen Serverstand an, SHALL sie offene Ansichten mit Cardio-Einheiten neu laden lassen. Das MUST auch nach einem abgebrochenen Pull, nach „Serverstand übernehmen“ und nach einem Gerätewechsel gelten. Je Sync-Lauf MUST es höchstens eine solche Meldung geben.

#### Scenario: Pull bricht nach der ersten Seite ab

- **GIVEN** das Tagebuch ist offen, und die erste Seite eines Pulls bringt eine Cardio-Einheit eines anderen Geräts
- **WHEN** die zweite Seite mit einem Serverfehler scheitert
- **THEN** zeigt das Tagebuch die Einheit ohne erneutes Öffnen

### Requirement: Abgelaufene Sitzung und Kontowechsel

Die Anwendung MUST bei `401 Unauthorized` den Sync anhalten, ausstehende Daten im lokalen Bereich des ursprünglichen Nutzers erhalten und eine erneute Anmeldung verlangen. Sie MUST verhindern, dass diese Daten unter einem später angemeldeten anderen Konto angezeigt oder gesendet werden.

#### Scenario: Sitzung läuft vor Upload ab

- **GIVEN** für Nutzer A stehen lokale Änderungen aus und seine Sitzung ist abgelaufen
- **WHEN** die Anwendung synchronisieren möchte
- **THEN** bleiben die Änderungen erhalten, der Sync pausiert und Nutzer A wird zur erneuten Anmeldung aufgefordert

#### Scenario: Anderer Nutzer meldet sich an

- **GIVEN** ausstehende Änderungen von Nutzer A liegen lokal vor
- **WHEN** sich Nutzer B auf demselben Gerät anmeldet
- **THEN** sieht und synchronisiert Nutzer B diese Änderungen nicht

### Requirement: Versionierte Konflikterkennung

Der Server MUST veränderliche Ressourcen gegen ihre vom Client angegebene Basisversion prüfen und darf konkurrierende Änderungen nicht still überschreiben. Die Anwendung SHALL den lokalen und den aktuellen Serverstand als behebbaren Konflikt anzeigen.

#### Scenario: Übereinstimmende Basisversion

- **GIVEN** die Basisversion der Mutation entspricht der aktuellen Serverversion
- **WHEN** der Server die gültige Mutation verarbeitet
- **THEN** speichert er die Änderung mit einer neuen Version

#### Scenario: Veraltete Basisversion

- **GIVEN** dieselbe Ressource wurde seit der lokalen Bearbeitung serverseitig verändert
- **WHEN** die Mutation mit veralteter Basisversion eintrifft
- **THEN** antwortet der Server mit `409 Conflict`, verändert die Ressource nicht und liefert die zur Auflösung nötige aktuelle Version

#### Scenario: Nutzer löst Konflikt auf

- **GIVEN** ein Konflikt enthält lokalen und aktuellen Serverstand
- **WHEN** der Nutzer ausdrücklich einen Stand übernimmt oder seine lokale Änderung auf die aktuelle Version erneut anwendet
- **THEN** wird eine neue Mutation mit der aktuellen Basisversion erzeugt und der verworfene Stand nicht stillschweigend verwendet

### Requirement: Begrenzter Mehrgeräte- und Hintergrundbetrieb

Die App MUST kenntlich machen, dass nur ein aktiv schreibendes Gerät pro Nutzer unterstützt wird. Parallele Änderungen eines anderen Geräts oder des Servers SHALL sie nur zusammenführen, wenn sie andere Felder oder Einträge betreffen. Die Anwendung SHALL im Vordergrund, beim Start und nach wiederhergestellter Verbindung synchronisieren, darf aber keinen abgeschlossenen Sync während iOS-Suspendierung versprechen.

#### Scenario: Parallel auf zwei Geräten geändert

- **GIVEN** zwei Geräte ändern dasselbe Feld derselben Ressource ausgehend von derselben Basisversion verschieden
- **WHEN** beide Geräte synchronisieren
- **THEN** wird höchstens eine Änderung direkt akzeptiert und die andere als sichtbarer Konflikt behandelt

#### Scenario: App wird vor dem Sync suspendiert

- **GIVEN** lokale Mutationen stehen aus und die App wird von iOS suspendiert
- **WHEN** kein Hintergrundprozess ausgeführt wird
- **THEN** bleiben die Mutationen lokal ausstehend und der Sync wird beim nächsten geeigneten Vordergrundzeitpunkt erneut versucht

### Requirement: Verständlicher Synchronisationsstatus

Die Anwendung MUST pro Nutzer mindestens den Offline-Status, die Anzahl ausstehender Änderungen, laufenden Sync, Zeitpunkt des letzten Erfolgs sowie blockierte Authentifizierungs-, Validierungs- oder Konfliktfehler anzeigen.

#### Scenario: Alles synchronisiert

- **GIVEN** es bestehen keine ausstehenden oder blockierten Mutationen
- **WHEN** der Nutzer den Sync-Status öffnet
- **THEN** zeigt die Anwendung den letzten erfolgreichen Abgleich und den vollständig synchronisierten Zustand

#### Scenario: Manuelles Retry

- **GIVEN** ausstehende Mutationen konnten wegen eines vorübergehenden Fehlers nicht synchronisiert werden
- **WHEN** der Nutzer bei bestehender Verbindung einen erneuten Versuch auslöst
- **THEN** startet die Anwendung einen neuen idempotenten Sync und aktualisiert den sichtbaren Status

### Requirement: Dauerhafte atomare Offline-Daten

Die App MUST Fachänderung und Outbox atomar vor der Speicherbestätigung sichern und Konto-Daten, Cursor, Konflikte, Tombstones und historische Snapshots dauerhaft isolieren. Schema-Upgrades MUST bestehende Daten erhalten oder vollständig zurückrollen. Fehlgeschlagene Transaktionen DÜRFEN weder teilweise Änderungen noch eine Speicherbestätigung erzeugen.

#### Scenario: Prozessende nach Bestätigung
- **GIVEN** eine offline gespeicherte Mutation von Konto A
- **WHEN** der Prozess beendet und die App ohne Netz wieder geöffnet wird
- **THEN** bleiben Fachdaten und dieselbe Mutation-ID erhalten und sind ausschließlich im lokalen Profil A verfügbar

#### Scenario: Speicherupgrade bricht ab
- **GIVEN** ein vorhandenes lokales Schema mit ausstehenden Mutationen
- **WHEN** ein Schema-Upgrade oder Fach-/Outbox-Commit scheitert
- **THEN** bleibt der letzte konsistente Stand erhalten und die App zeigt einen Wiederherstellungspfad ohne stilles Zurücksetzen

### Requirement: Sync-Protokoll-Parität

Die App MUST die aktuelle Protokollversion verwenden, stabile Mutation-IDs, Reihenfolge/Dependencies, aktive Writer-Regeln, idempotenten Replay, Tombstones und atomare Batch-/Cursor-Übernahme respektieren. Timeout, Prozessabbruch, 401, 409, Serverfehler und inkompatibles Protokoll MUST nachvollziehbar behandelt werden. Garantierter iOS-Hintergrund-Sync DARF nicht vorausgesetzt werden.

#### Scenario: Antwort nach Serverannahme geht verloren
- **GIVEN** der Server hat eine Mutation angewendet
- **WHEN** die Antwort verloren geht und der Client nach Neustart erneut sendet
- **THEN** verwendet er dieselbe Mutation-ID und erzeugt keine zusätzliche fachliche Wirkung

#### Scenario: Konflikt bewusst lösen
- **GIVEN** lokale und serverseitige Änderungen kollidieren
- **WHEN** der Nutzer den sichtbaren Konflikt löst
- **THEN** bleibt der alte Stand nachvollziehbar und eine bestätigte neue Änderung verwendet eine neue Mutation-ID und die aktuelle Basisversion

#### Scenario: Pull-Commit scheitert
- **GIVEN** ein heruntergeladener Batch enthält Änderungen und einen neuen Cursor
- **WHEN** dessen lokale Transaktion abbricht
- **THEN** bleibt der alte Cursor erhalten und derselbe Batch kann vollständig erneut angewendet werden

### Requirement: Abgesicherte Geräteübergabe

Das Schreibgerät SHALL seine Schreibrechte an eine andere eigene Installation übergeben, nachdem es alle offenen Änderungen gesendet hat. Der Server MUST die Übergabe an Konto, Quelle und bestätigte Revision binden, einen Einmalcode ausgeben, ihn nach 15 Minuten verfallen lassen und währenddessen Mutationen ablehnen. Das Ziel MUST registriert sein und bis zur gesperrten Revision gelesen haben; ein ungültiger Code löst keinen Wechsel aus.

#### Scenario: Übergabe gelingt
- **GIVEN** das alte iPhone ist Schreibgerät und hat keine offenen Änderungen
- **WHEN** der Nutzer dort „Dieses Gerät ablösen“ wählt und auf dem neuen iPhone den Wechselcode einfügt und den Gerätewechsel bestätigt
- **THEN** ist nur noch das neue iPhone Schreibgerät, und beide behalten ihre lokalen Daten

#### Scenario: Server hat sich geändert
- **GIVEN** zwischen Bestätigung der Revision und Beginn der Übergabe kam eine Änderung an
- **WHEN** die Quelle die Übergabe beginnt
- **THEN** lehnt der Server mit `stale_revision` ab und die Quelle bleibt Schreibgerät

#### Scenario: Abbruch, Ablauf oder verlorene Antwort
- **GIVEN** eine Übergabe ist begonnen
- **WHEN** die Quelle sie abbricht, sie abläuft oder die Antwort auf den Abschluss verloren geht
- **THEN** bleibt ohne Abschluss die Quelle Schreibgerät, ein wiederholter erfolgreicher Abschluss desselben Ziels ist idempotent und kein fremdes Gerät erhält Schreibrechte

#### Scenario: Abschluss nach Absturz
- **GIVEN** der Server hat den Abschluss angewendet und die App wurde vor der Antwort beendet
- **WHEN** die App aus ihrem geschützten Übergabe-Datensatz im Keychain neu startet
- **THEN** gleicht sie denselben Abschluss ab, erlaubt erst danach Schreibzugriffe und erzeugt keine zweite Übernahme

### Requirement: Direkte Übernahme nach einer Übergabe gesperrt

Nach der ersten abgeschlossenen Übergabe MUST der Server eine direkte Übernahme der Schreibrechte für dieses Konto mit `handover_required` ablehnen. Solange eine Übergabe läuft, MUST er eine direkte Übernahme mit `handover_in_progress` ablehnen. Eine Registrierung ohne Übernahme bleibt möglich.

#### Scenario: Übernahme nach Gerätewechsel
- **GIVEN** das Konto hat die Schreibrechte einmal per Übergabe gewechselt
- **WHEN** ein anderes Gerät die Schreibrechte direkt übernehmen will
- **THEN** antwortet der Server mit `handover_required` und das Schreibgerät bleibt unverändert

### Requirement: Ein wartender Stand je Ressource

Lokale Änderungen SHALL den noch nicht gesendeten Eintrag derselben Ressource ersetzen, sodass höchstens ein wartender Eintrag mit dem neuesten Stand übertragen wird. Bereits gesendete Einträge MUST unverändert bleiben. Änderungen des Nutzerprofils, der Pausenvorgaben, des Körperziels, wiederverwendbarer Mahlzeiten und des Zielplans MUST einzeln warten. Bei den ersten vier entspricht der Body nicht der Arbeitskopie (geänderte Felder, Übernahmemodus, erwartetes aktives Ziel, Archivstatus).

#### Scenario: Offline begonnen und beendet
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer ein Training startet, Sätze einträgt und es beendet
- **THEN** wartet genau ein Eintrag „Training anlegen“ mit dem beendeten Training

#### Scenario: Angelegt und gelöscht
- **GIVEN** ein lokal angelegtes, noch nicht gesendetes Training
- **WHEN** der Nutzer es löscht
- **THEN** wartet für dieses Training kein Eintrag mehr

#### Scenario: Zwei Profiländerungen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer erst die Größe und danach den Ruhepuls im Profil ändert
- **THEN** warten zwei Einträge, der erste nur mit der Größe, der zweite nur mit dem Ruhepuls

#### Scenario: Zwei Änderungen der Pausenvorgaben
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer erst die Pause nach Aufwärmsätzen und danach die nach normalen Sätzen ändert
- **THEN** warten zwei Einträge mit je einem Feld, und nach dem Senden hat der Server beide Werte

### Requirement: Selbstheilung eindeutiger Konflikte

Lehnt der Server einen veralteten Zwischenstand ab und ist die Lage eindeutig, SHALL die App den Konflikt ohne Rückfrage lösen. Bei `stale_base_version` MUST der Server die aktuelle Version nur nennen, wenn alle Versionen über der Basis vom selben Gerät stammen. Ist sie neuer als jede gezogene, SHALL das Schreibgerät seinen Stand einmal je Ressource und Version darauf aufsetzen und erneut senden. Echte Doppeländerungen MUST in der Konfliktliste erscheinen.

#### Scenario: Veraltetes aktives Training
- **GIVEN** der Server lehnt „Training anlegen“ mit „anderes Training aktiv“ ab und lokal ist das Training inzwischen beendet
- **WHEN** der Sync die Ablehnung erhält
- **THEN** sendet die App einmal automatisch das beendete Training und es entsteht kein Konflikt

#### Scenario: Verlorene Antwort auf eine Anlage
- **GIVEN** der Server hat „Training anlegen“ gespeichert, die Antwort erreichte die App nicht
- **WHEN** die App das Training erneut sendet und `stale_base_version` mit Serverversion 1 erhält
- **THEN** sendet sie ihren Stand als Speicherung auf Version 1 und es entsteht kein Konflikt

#### Scenario: Direkt übernommen
- **GIVEN** das Gerät hat gerade mit „Übernehmen“ das Schreibrecht erhalten und noch nicht gezogen
- **WHEN** ein Eintrag mit `stale_base_version` und einer unbekannten Serverversion abgelehnt wird
- **THEN** setzt die App nicht auf, sondern der Eintrag wird zum Konflikt, bis der Pull den Serverstand geliefert hat

#### Scenario: Fremde Version beim Senden
- **GIVEN** der Assistent hat einen Eintrag an den Ernährungstag gehängt, den das Telefon mit Basis 3 geändert und noch nicht gesendet hat
- **WHEN** das Telefon seine Änderung sendet
- **THEN** antwortet der Server `stale_base_version` ohne Version, und die App überschreibt den Tag nicht

### Requirement: Abhängigkeiten abwarten

Eine Änderung, die auf eine noch nicht vom Server bestätigte lokale Ressource verweist, SHALL erst nach dieser gesendet werden und MUST NOT wegen der fehlenden Referenz als Konflikt enden.

#### Scenario: Training mit neuer Übung
- **GIVEN** eine neue eigene Übung und ein Training damit, beide noch nicht gesendet
- **WHEN** synchronisiert wird
- **THEN** wird zuerst die Übung und danach das Training gesendet

### Requirement: Sichtbarer Sync-Zustand

Ist das Gerät nicht Schreibgerät, SHALL die App das in allen Tabs mit einer Übernahme-Möglichkeit anzeigen. Bestehen Konflikte, SHALL sie in allen Tabs die Anzahl nicht gespeicherter Änderungen mit einem Weg zur Konfliktliste zeigen. Unter Mehr SHALL der Zeitpunkt des letzten Syncs und die Anzahl wartender Änderungen stehen.

#### Scenario: Nicht Schreibgerät
- **GIVEN** ein anderes Gerät ist Schreibgerät
- **WHEN** der Nutzer einen beliebigen Tab öffnet
- **THEN** sieht er den Hinweis „Dieses iPhone lädt nichts hoch“ mit „Übernehmen“

#### Scenario: Abgelehnte Änderungen
- **GIVEN** zwei Trainings stehen im Konflikt
- **WHEN** der Nutzer einen beliebigen Tab öffnet
- **THEN** sieht er „2 Änderungen nicht gespeichert“ und „Ansehen“ öffnet die Konfliktliste

### Requirement: Lokalen Stand erzwingen

Für einen Sync-Konflikt SHALL der Nutzer den aktuellen lokalen Stand der Ressource erzwingen können. Die App MUST alle wartenden Änderungen dieser Ressource durch eine Änderung ersetzen, die den lokalen Stand überträgt, und MUST Server-Löschungen nicht wiederbeleben. Für das Nutzerprofil MUST die App das Erzwingen nicht anbieten, weil es aus einer Übernahme oder einer Änderung einzelner Felder eine Speicherung aller Felder machte; „Serverstand nutzen“ und „Erneut senden“ bleiben.

#### Scenario: Altes aktives Training
- **GIVEN** ein Konflikt „active_workout_exists“ für ein Training, das lokal inzwischen beendet ist und auf dem Server nicht existiert
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt und bestätigt
- **THEN** sendet die App das beendete Training als Neuanlage und der Konflikt verschwindet nach erfolgreichem Sync

#### Scenario: Lokal gelöscht und nie auf dem Server
- **GIVEN** ein Konflikt für ein Training, das lokal gelöscht ist und auf dem Server nie existierte
- **WHEN** der Nutzer den lokalen Stand erzwingt
- **THEN** werden Konflikt und wartende Änderungen entfernt und nichts gesendet

#### Scenario: Konflikt im Profil
- **GIVEN** ein Konflikt für eine Profiländerung
- **WHEN** die Konfliktliste ihn zeigt
- **THEN** heißt die Zeile „Persönliche Daten“, und „Lokalen Stand erzwingen“ fehlt

### Requirement: Konflikte gesammelt lösen

Die Konfliktliste SHALL eine Mehrfachauswahl mit „Alle auswählen“ bieten. Gesammeltes Erzwingen MUST in der ursprünglichen Reihenfolge der Änderungen erfolgen und anschließend synchronisieren.

#### Scenario: Übung vor Training
- **GIVEN** Konflikte für eine eigene Übung und ein Training, das diese Übung nutzt
- **WHEN** der Nutzer beide auswählt und erzwingt
- **THEN** wird die Übung vor dem Training gesendet

### Requirement: Verständliche Konfliktgründe

Jede Konfliktzeile SHALL den Namen der Ressource und einen deutschen Grund zeigen. „Serverstand nutzen“ MUST nur angeboten werden, wenn ein Serverstand vorhanden ist.

#### Scenario: Ohne Serverstand
- **GIVEN** ein Konflikt für ein Training, das der Server nie hatte
- **WHEN** die Konfliktliste angezeigt wird
- **THEN** fehlt „Serverstand nutzen“ und „Lokalen Stand erzwingen“ ist verfügbar

### Requirement: Neue Ressourcen nur für Apps, die sie kennen

Jeder Ressourcentyp SHALL ein Mindestprotokoll haben; ein Pull ohne `protocolVersion` MUST als Protokoll 3 gelten. Der Server DARF einem Client keine Änderung eines Typs liefern, den dessen Protokoll nicht kennt, und MUST davor anhalten; ist davor nichts zu liefern oder registriert sich ein solcher Client bei einem Konto mit solchen Änderungen, antwortet er mit `upgrade_required`. Für `TrainingSchedule` gilt `SyncProtocol.TrainingBreaksVersion`.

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

#### Scenario: App mit Protokoll 10 nach einer Rhythmusänderung

- **GIVEN** ein Gerät des Kontos mit Protokoll `SyncProtocol.TrainingBreaksVersion` hat den Rhythmus gespeichert
- **WHEN** eine App mit Protokoll 10 desselben Kontos abruft, sich registriert oder einen Rhythmus sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und eine App mit Protokoll `SyncProtocol.TrainingBreaksVersion` erhält den Rhythmus

### Requirement: Update nötig ohne Datenverlust

Die App MUST bei jeder Registrierung, auch bei der Geräteübergabe, sowie bei Push und Pull dieselbe aktuelle Protokollversion nennen. Unbekannte Ressourcentypen und `upgrade_required` MUST sie als „Bitte App aktualisieren“ melden, ohne Cursor oder lokale Daten zu ändern. Wegen `upgrade_required` angehaltene Einträge SHALL sie nur nach einem App-Update erneut senden.

#### Scenario: Unbekannter Typ in der neuen App

- **GIVEN** der Server liefert einen Ressourcentyp, den die App nicht kennt
- **WHEN** die App den Batch anwenden will
- **THEN** rollt sie ihn zurück, behält den Cursor, zählt die davor angewendeten Batches im Bericht und zeigt „Bitte App aktualisieren“

#### Scenario: Nach dem Update

- **GIVEN** eine ältere App hat offene Einträge wegen `upgrade_required` angehalten
- **WHEN** die aktualisierte App sich erfolgreich mit höherer Protokollversion registriert
- **THEN** sendet sie diese Einträge wieder

#### Scenario: Ohne Update keine Schleife

- **GIVEN** der Server lehnt einen Eintrag beim Push mit `upgrade_required` ab
- **WHEN** dieselbe App-Version erneut synchronisiert
- **THEN** sendet sie den Eintrag nicht erneut, und der Hinweis „Bitte App aktualisieren“ bleibt, bis ein Lauf den Server erfolgreich erreicht

#### Scenario: Gerätewechsel nach dem ersten Wasser

- **GIVEN** auf dem Konto ist Wasser erfasst
- **WHEN** das neue iPhone die Übergabe abschließt
- **THEN** registriert es sich mit der aktuellen Protokollversion, der Server nimmt es an und es wird Schreibgerät

### Requirement: Protokoll 5 ohne Übungskategorien

Protokoll 5 SHALL den Ressourcentyp `ExerciseCategory` und das Feld `categoryIds` eigener Übungen nicht mehr kennen. `CustomExercise` MUST Protokoll 5 als Mindestprotokoll haben, damit ältere Apps keine Übungen ohne Kategorien erhalten oder senden. Server und App MUST Kategorien samt Zuordnungen und wartenden oder protokollierten Kategorie-Änderungen löschen, ohne andere offene Änderungen zu verlieren; `categoryIds` in älteren Einträgen SHALL ignoriert werden.

#### Scenario: Update mit wartender Kategorie
- **GIVEN** die App mit Protokoll 4 hat offline eine eigene Kategorie angelegt und eine eigene Übung geändert
- **WHEN** der Nutzer auf die App mit Protokoll 5 aktualisiert und synchronisiert
- **THEN** sendet sie nur die Übungsänderung ohne `categoryIds`, der Server nimmt sie an, und keine Kategorie bleibt lokal oder auf dem Server erhalten

#### Scenario: Alte App nach dem Update des Servers
- **GIVEN** das Konto hat eine eigene Übung und ein zweites Gerät mit einer App mit Protokoll 4
- **WHEN** das zweite Gerät synchronisiert
- **THEN** antwortet die Registrierung mit `upgrade_required`, und die App behält ihre offenen Änderungen bis zum Update

### Requirement: Fremde Änderungen zusammenführen

Zieht die App eine fremde Änderung einer Ressource mit wartenden Änderungen, SHALL sie Basis, eigenen und neuen Serverstand zusammenführen: Was nur eine Seite geändert hat, gilt, und neue Einträge beider Seiten bleiben. Danach MUST genau eine wartende Änderung mit diesem Stand auf der gezogenen Version stehen und im selben Lauf gesendet werden. Bei Widerspruch oder fehlender Basis MUST ein sichtbarer Konflikt bleiben; ein neuer Tag mit Health-Werten, Körpermaßen oder Wasser hat eine leere Basis.

#### Scenario: Assistent und Telefon am selben Tag
- **GIVEN** das Telefon hat am Ernährungstag (Version 3) offline den Eintrag „Banane“ hinzugefügt und der Assistent danach „Skyr“ (Version 4)
- **WHEN** das Telefon synchronisiert
- **THEN** enthält der Tag auf dem Server und in der App „Banane“ und „Skyr“, und es bleibt kein Konflikt

#### Scenario: Wasser von beiden Seiten
- **GIVEN** der Server hat 1.000 ml, das Telefon hat offline 250 ml hinzugefügt und der Assistent 500 ml
- **WHEN** das Telefon synchronisiert
- **THEN** stehen 1.750 ml am Tag

#### Scenario: Derselbe Eintrag verschieden geändert
- **GIVEN** das Telefon hat die Menge von „Skyr“ auf 150 g geändert und der Assistent auf 250 g
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Tag in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Tag aus Apple Health auf zwei Geräten neu
- **GIVEN** auf dem Server liegt für heute der Schlaf aus Apple Health, und ein zweites Gerät hat den Tag offline nur mit dem Ruhepuls angelegt
- **WHEN** es synchronisiert
- **THEN** hat der Tag auf dem Server und in der App beide Werte, und es bleibt kein Konflikt

#### Scenario: Neuer Tag aus Apple Health mit verschiedenen Werten
- **GIVEN** auf dem Server liegen für heute 455 Minuten Schlaf, und ein zweites Gerät hat den Tag offline mit 440 Minuten angelegt
- **WHEN** es synchronisiert
- **THEN** erscheint der Tag in der Konfliktliste mit lokalem und Serverstand

### Requirement: Neuer Wassertag auf zwei Geräten

Hat ein Gerät einen Wassertag offline angelegt, den der Server inzwischen von einem anderen Gerät oder vom Assistenten kennt, MUST die App die eigenen Zugaben zur Servermenge addieren, höchstens bis 10.000 ml. Hat der Nutzer die Menge offline gesetzt statt addiert, MUST die gesetzte Menge gelten. Bis der Server die eigene Änderung bestätigt, MUST das für jeden weiteren fremden Stand gelten, auch unter anderer ID. Ein Konflikt MUST NOT entstehen.

#### Scenario: Zugaben auf beiden Geräten
- **GIVEN** der Server hat für heute 500 ml vom ersten Gerät, und ein zweites Gerät hat den Tag offline mit 250 ml angelegt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 750 ml auf dem Server und in der App, es wartet keine Änderung mehr, und es bleibt kein Konflikt

#### Scenario: Menge offline gesetzt
- **GIVEN** der Server hat für heute 500 ml vom ersten Gerät, und der Nutzer hat auf einem zweiten Gerät den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Summe über der Obergrenze
- **GIVEN** der Server hat für heute 9.900 ml vom ersten Gerät, und ein zweites Gerät hat den Tag offline mit 250 ml angelegt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 10.000 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Erstes Gerät hat mehrmals geschrieben
- **GIVEN** der Server hat für heute erst 300 ml und danach 800 ml vom ersten Gerät, und der Nutzer hat auf einem zweiten Gerät den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das zweite Gerät beide Stände in einem Lauf zieht
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Assistent hat den Tag mehrmals geändert
- **GIVEN** der Assistent hat für heute unter einer anderen ID erst 500 ml und danach 800 ml eingetragen, und der Nutzer hat auf dem Telefon den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das Telefon beide Stände in einem Lauf zieht
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Zugabe nach einem höheren Zwischenstand
- **GIVEN** der Assistent hat für heute unter einer anderen ID erst 9.900 ml und danach 500 ml eingetragen, und das Telefon hat den Tag offline mit 250 ml angelegt
- **WHEN** das Telefon beide Stände in einem Lauf zieht
- **THEN** stehen 750 ml auf dem Server und in der App, und es bleibt kein Konflikt

### Requirement: Protokoll 6 mit Zusammenführen

Protokoll 6 SHALL bedeuten, dass die App fremde Änderungen zusammenführt. Es kommt kein Ressourcentyp hinzu; Apps mit Protokoll 5 MUST weiter synchronisieren können.

#### Scenario: App mit Protokoll 5
- **GIVEN** der Server kennt Protokoll 6
- **WHEN** eine App mit Protokoll 5 sich registriert, zieht und sendet
- **THEN** nimmt der Server sie wie bisher an

### Requirement: Protokoll 7 führt Trainingstypen zusammen

Ab Protokoll 7 SHALL die App fremde Änderungen an Trainingsplänen, dem Rhythmus, Trainings und eigenen Übungen zusammenführen: Planeinträge und Übungen eines Trainings je ID. Die Sätze einer Übung, die Mobilitätseinträge eines Trainings sowie Slots, Verschiebungen und Ausnahmen des Rhythmus MUST je als ein Wert gelten. Archiviert die fremde Seite einen Plan oder eine Übung mit wartenden eigenen Änderungen, MUST es ein Konflikt sein. Apps mit Protokoll 5 und 6 MUST weiter synchronisieren.

#### Scenario: Plan von beiden Seiten geändert
- **GIVEN** das Telefon hat den Plan „Push“ (Version 3) offline in „Push A“ umbenannt, und der Assistent hat danach die Arbeitssätze eines Eintrags geändert und einen Eintrag angehängt (Version 4)
- **WHEN** das Telefon synchronisiert
- **THEN** heißt der Plan auf dem Server und in der App „Push A“, enthält die geänderten Sätze und den neuen Eintrag, und es bleibt kein Konflikt

#### Scenario: Sätze derselben Übung
- **GIVEN** das Telefon hat in einem beendeten Training die Wiederholungen eines Satzes korrigiert, der Assistent das Gewicht eines anderen Satzes derselben Übung
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Training in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Plan fremd archiviert
- **GIVEN** das Telefon hat den Plan „Push“ offline umbenannt und der Assistent ihn archiviert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Plan in der Konfliktliste, statt die Umbenennung still zu verwerfen

#### Scenario: Plan auf beiden Seiten archiviert
- **GIVEN** das Telefon hat den Plan „Push“ offline archiviert und der Assistent ihn ebenfalls
- **WHEN** das Telefon synchronisiert
- **THEN** ist der Plan archiviert, es bleibt kein Konflikt und die App sendet nichts mehr

#### Scenario: Gleiche Slots, neuer Startslot
- **GIVEN** das Telefon hat offline ein Training übersprungen, und der Assistent hat den Rhythmus mit denselben Slots, aber einem anderen Startslot neu gespeichert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste

#### Scenario: Rhythmus ersetzt, Training verlegt
- **GIVEN** das Telefon hat den Rhythmus offline durch einen neuen Zyklus ersetzt, und der Assistent hat danach ein Training des alten Rhythmus verlegt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste, statt die Verlegung auf den neuen Zyklus zu übertragen

#### Scenario: App mit Protokoll 6
- **GIVEN** der Server kennt Protokoll 7
- **WHEN** eine App mit Protokoll 6 sich registriert, zieht und sendet
- **THEN** nimmt der Server sie wie bisher an

#### Scenario: Mobilitätseinträge von beiden Seiten geändert
- **GIVEN** das Telefon hat in einem beendeten Training die Dauer eines Mobilitätseintrags geändert, und ein zweites Gerät hat dort einen weiteren Mobilitätseintrag angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Training in der Konfliktliste mit lokalem und Serverstand

### Requirement: Sync-Aktionen mit sichtbarem Ergebnis

Das Ergebnis von „Jetzt synchronisieren“ SHALL in der Fußnote stehen, mit Erfolgs- oder Warn-Haptik und VoiceOver-Ansage; offline MUST die Zeile deaktiviert sein und den Grund nennen. Im Screen „Sync & Gerät“ MUST eine neue Status- oder Fehlermeldung ins Bild gescrollt und angesagt werden, bei reduzierter Bewegung ohne Animation.

#### Scenario: Synchronisieren offline
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer den Abschnitt „Synchronisierung“ unter Mehr sieht
- **THEN** ist „Jetzt synchronisieren“ deaktiviert und die Fußnote sagt, dass es nur mit Verbindung geht

#### Scenario: Ergebnis wird angesagt
- **GIVEN** das Gerät ist online
- **WHEN** der Nutzer „Jetzt synchronisieren“ tippt und der Lauf abschließt
- **THEN** steht das Ergebnis in der Fußnote, VoiceOver sagt es an und das Gerät gibt Erfolgs-Haptik

### Requirement: Konfliktauswahl und Schreibgerät-Hinweis nach iOS-Muster

„Auswählen“ und „Auswahl beenden“ SHALL in der Toolbar stehen, ausgewählte Konflikte MUST für VoiceOver als „ausgewählt“ gelten. „Übergabe abbrechen“ SHALL rot sein. Der Hinweis „Dieses iPhone lädt nichts hoch“ MUST bei großer Schrift den Knopf unter den Text stellen und eine erfolgreiche Übernahme bestätigen.

#### Scenario: Konflikte auswählen
- **GIVEN** es gibt ungelöste Konflikte
- **WHEN** der Nutzer in der Toolbar „Auswählen“ und danach einen Konflikt antippt
- **THEN** trägt die Zeile einen Haken und VoiceOver liest sie als ausgewählt

#### Scenario: Hinweis bei großer Schrift
- **GIVEN** die Textgröße ist auf das Doppelte gestellt und ein anderes Gerät schreibt
- **WHEN** der Hinweis „Dieses iPhone lädt nichts hoch“ erscheint
- **THEN** steht „Übernehmen“ unter dem Text und nichts läuft über

### Requirement: Profiländerungen im Sync

Abweichend von „Fremde Änderungen zusammenführen“ gilt für das Nutzerprofil: Die App MUST nur normale Änderungen zusammenführen, und die zusammengeführte Änderung MUST genau deren Felder nennen. Übernahmen MUST nie zusammengeführt werden und warten unverändert weiter; die App zeigt den Serverstand mit den noch füllbaren Werten. Hat das Gerät das Profil nie gezogen, MUST es vom leeren Profil ausgehen. Ein Konflikt entsteht nur, wenn beide Seiten dasselbe Feld verschieden ändern.

#### Scenario: Profil von beiden Seiten
- **GIVEN** das Telefon hat offline die Größe geändert und der Assistent danach die maximale Herzfrequenz gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** wartet eine Änderung, die nur die Größe nennt, und beide Werte stehen im Profil

#### Scenario: Übernahme und fremde Änderung
- **GIVEN** auf einem Gerät, das nicht schreibt, wartet eine Übernahme mit Größe und maximaler Herzfrequenz, und ein anderes Gerät hat inzwischen die Größe gesetzt
- **WHEN** das Gerät synchronisiert
- **THEN** entsteht kein Konflikt, die App zeigt die Größe des anderen Geräts und die übernommene Herzfrequenz, und die Übernahme wartet unverändert

#### Scenario: Übernahme und Änderung warten zusammen
- **GIVEN** auf dem Telefon warten offline eine Übernahme mit dem Ruhepuls und danach eine Änderung der Größe, und der Assistent setzt die maximale Herzfrequenz
- **WHEN** das Telefon synchronisiert
- **THEN** entsteht kein Konflikt, und Ruhepuls, Größe und maximale Herzfrequenz stehen im Profil

#### Scenario: Gerät ohne gezogenes Profil
- **GIVEN** Gerät B hat das Profil nie gezogen und speichert offline die Größe, während Gerät A das Profil mit dem Geschlecht anlegt
- **WHEN** Gerät B synchronisiert
- **THEN** entsteht kein Konflikt, und das Profil hat die Größe von B und das Geschlecht von A

### Requirement: Offline nutzbare Kernreise

Die Anwendung MUST nach einem erfolgreichen Online-Start die lokal vorhandenen Check-ins, Ziele, Übungen, Pläne, Rhythmus, laufenden Trainings, Vorwerte, Trainingshistorie, Cardio-Einheiten und Ernährungsdaten ohne Netzwerkverbindung lesbar machen und erlaubte Trackingänderungen offline annehmen. Online-Funktionen MUST offline eindeutig als nicht verfügbar gekennzeichnet werden.

#### Scenario: Training ohne Verbindung

- **GIVEN** die benötigten Nutzerdaten wurden zuvor lokal gespeichert
- **WHEN** der Nutzer die App ohne Netzverbindung öffnet
- **THEN** kann er die lokale Kernreise verwenden und sieht den Offline-Zustand

#### Scenario: KI-Schätzung offline öffnen

- **GIVEN** das Gerät besitzt keine Netzverbindung
- **WHEN** der Nutzer eine KI-Schätzung einer Mahlzeit anfordert
- **THEN** wird die Anfrage nicht vorgetäuscht, sondern als online erforderliche Funktion mit Retry-Möglichkeit angezeigt

### Requirement: Gerätewechsel in der App

In der App SHALL das Schreibgerät „aktives Gerät“ und das Übergabepaket „Wechselcode“ heißen; die technischen Einzelfelder stehen unter „Erweitert“. Lokale Daten bleiben bei der Übergabe auf beiden Geräten erhalten.

#### Scenario: Wechselcode einfügen
- **GIVEN** das alte iPhone hat „Dieses Gerät ablösen“ gewählt und einen Wechselcode erzeugt
- **WHEN** der Nutzer auf dem neuen iPhone unter „Sync & Gerät“ „Wechselcode einfügen“ wählt
- **THEN** übernimmt die App den Code ohne einzelne Felder, und die Felder stehen nur unter „Erweitert“

### Requirement: Rhythmus mit Reihenfolge im Sync

Der Rhythmus SHALL den Modus Reihenfolge mit Plan „als Nächstes“, dessen Festlegungszeitpunkt und Wochenziel tragen; sein Mindestprotokoll nennt „Pausen und frühere Wochenziele im Sync“. Beim Zusammenführen fremder Änderungen MUST Plan „als Nächstes“ samt Festlegungszeitpunkt wie die Slots als ein Wert gelten, ebenso das Wochenziel.

#### Scenario: Offline übersprungen
- **GIVEN** das Gerät ist offline und in der Reihenfolge A, B, C ist B als Nächstes dran
- **WHEN** der Nutzer überspringt und sich danach wieder verbindet
- **THEN** hat der Server C als Plan „als Nächstes“ mit dem Zeitpunkt des Überspringens

#### Scenario: Beide Seiten legen fest
- **GIVEN** das Telefon hat offline C als Nächstes festgelegt, und der Assistent hat danach A festgelegt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste

### Requirement: Pausenvorgaben als Sync-Ressource

`TrainingRestSettings` SHALL je Konto eine Ressource unter fester ID mit `warmupRestSeconds` und `normalRestSeconds` (je 5–1800) sein. Ohne Ressource gelten 120 und 180 in Version 0, und Lesen MUST nichts speichern. `saveTrainingRestSettings` MUST mindestens ein Feld nennen, nur genannte Felder ändern und `null`, unbekannte Felder oder ungültige Werte mit `invalid_payload` ablehnen; jede angewandte Mutation erhält eine neue Version.

#### Scenario: Erste Änderung offline
- **GIVEN** Gerät A hat nie Pausenvorgaben gespeichert und ändert offline nur Aufwärmen auf 90
- **WHEN** Gerät A wieder online synchronisiert und Gerät B danach abruft
- **THEN** speichert der Server 90 und 180 in Version 1, Gerät B zeigt beide Werte, und eine Wiederholung derselben Mutation erzeugt keine weitere Version

#### Scenario: Ungültige Werte
- **WHEN** eine Mutation Aufwärmen 4, Normal 1801, `null` oder ein unbekanntes Feld sendet
- **THEN** lehnt der Server sie mit `invalid_payload` ab, und 5 sowie 1800 werden angenommen

#### Scenario: Wert bereits gleich
- **GIVEN** auf dem Telefon wartet Normal 180, und der Server hat bereits 180 in Version 2
- **WHEN** der Server die Mutation auf Basis 2 anwendet
- **THEN** quittiert er sie mit Version 3, und der Eintrag verschwindet beim nächsten Pull aus der Outbox

### Requirement: Pausenvorgaben in Protokoll 12

`TrainingRestSettings` MUST Protokoll 12 verlangen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Pausenvorgaben MUST mit `upgrade_required` enden, ohne dass die App die Ressource erhält oder offene Änderungen verliert.

#### Scenario: App mit Protokoll 11 nach Pausenvorgaben
- **GIVEN** ein Gerät des Kontos mit Protokoll 12 hat Pausenvorgaben gespeichert
- **WHEN** eine App mit Protokoll 11 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 12 erhält die Vorgaben

### Requirement: Pausenvorgaben zusammenführen

Für Pausenvorgaben MUST die App fremde Änderungen je Feld zusammenführen: eigene Seite sind nur die Felder ihrer wartenden Änderungen, und die zusammengeführte Änderung nennt genau diese. Hat das Gerät die Ressource nie gezogen, gilt 120/180 in Version 0 als Basis. Verschiedene Werte desselben Felds MUST als Konflikt in der Konfliktliste erscheinen.

#### Scenario: Verschiedene Felder
- **GIVEN** das Telefon hat offline Aufwärmen auf 90 geändert und der Assistent danach Normal auf 240 gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** stehen 90 und 240 auf dem Server, und die gesendete Änderung nennt nur Aufwärmen

#### Scenario: Dasselbe Feld verschieden
- **GIVEN** das Telefon hat offline Normal auf 200 und der Assistent Normal auf 240 gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheinen die Pausenvorgaben in der Konfliktliste, und nach der Auflösung sendet die App eine Änderung auf der aktuellen Basis

### Requirement: Ernährungstage einmalig neu laden

Die App SHALL nach dem Update einmalig alle lokal gespeicherten Ernährungstage ohne wartende Änderung oder offenen Konflikt verwerfen und vollständig neu vom Server ziehen. Wartende Outbox-Einträge MUST erhalten bleiben und gesendet werden. Der Server SHALL nach der Migration für jeden betroffenen Ernährungstag einen neuen Feed-Eintrag mit Uhrzeiten anbieten, ohne die Version des Tags zu erhöhen.

#### Scenario: Update mit lokalen Tagen
- **GIVEN** die App hat 30 Ernährungstage lokal und eine wartende Änderung an heute
- **WHEN** die aktualisierte App startet und synchronisiert
- **THEN** zeigen alle Tage die Uhrzeiten vom Server und die wartende Änderung wird ohne Konflikt gesendet

### Requirement: Ernährungs-Payload-Parität prüfen

Ein automatisierter Test MUST jeden serialisierten Schlüssel von Ernährungseinträgen (Tag und Tagesvorlage), Gerichtsbestandteilen und gespeicherten Lebensmitteln, einschließlich der verschachtelten Nährwerte pro 100 g, über den öffentlichen Sync-Codec gegen den Server-Payload abgleichen. Abweichungen MUST ausschließlich in einer expliziten Zuordnung begründet sein; ein unbekannter Schlüssel ohne Zuordnung MUST den Test mit Feldpfad scheitern lassen.

#### Scenario: Neues serialisiertes Feld ohne Zuordnung
- **GIVEN** ein Eintrag serialisiert einen zusätzlichen Schlüssel, den die Zuordnung nicht kennt
- **WHEN** der Paritätstest läuft
- **THEN** scheitert er und nennt den Feldpfad des Schlüssels

#### Scenario: Verschachtelter Nährwert
- **GIVEN** ein Eintrag mit 150 g und Ballaststoffen 3 g pro 100 g
- **WHEN** der Codec den Tages-Payload erzeugt
- **THEN** enthält der Eintrag `fiberGramsPer100Grams` 3 und ein neuer Schlüssel unter `per100Grams` ohne Zuordnung lässt den Test scheitern

#### Scenario: Absichtliche Auslassung
- **GIVEN** ein Eintrag serialisiert berechnete `totals`
- **WHEN** der Codec den Payload erzeugt
- **THEN** fehlen `totals` im Payload, und die Begründung steht einmal in der Zuordnung

#### Scenario: Optionale Abwesenheit
- **GIVEN** ein Eintrag ohne Salz, Ballaststoffe, Koffein, Stückwerte und Uhrzeit, aber mit Ballaststoffen 0 in einem zweiten Eintrag
- **WHEN** der Codec den Payload erzeugt
- **THEN** fehlen die ungesetzten Schlüssel im ersten Eintrag und der zweite sendet `fiberGramsPer100Grams` 0

#### Scenario: Gespeichertes Lebensmittel
- **GIVEN** ein gespeichertes Lebensmittel mit Portionen, Barcodes und Werten je 100 g ohne Salz
- **WHEN** der Codec `saveSavedFood` erzeugt
- **THEN** enthält der Payload jeden Schlüssel des Modells außer Status und Zeitstempeln, `per100Grams` als Objekt mit `saltGrams` null, und ein neuer Schlüssel ohne Zuordnung lässt den Test scheitern

### Requirement: Cardio-Blöcke zusammenführen

Ab Protokoll 7 MUST die App die Cardio-Blöcke eines Plans oder Trainings beim Zusammenführen fremder Änderungen als einen Wert behandeln, wie die Mobilitätseinträge eines Trainings. Ändern beide Seiten sie verschieden, ist es ein Konflikt; ändert nur eine Seite sie, gilt ihr Stand.

#### Scenario: Cardio-Blöcke von beiden Seiten geändert
- **GIVEN** das Telefon hat offline die Zieldauer eines Cardio-Blocks im Plan „Push“ geändert, und der Assistent hat dort einen weiteren Cardio-Block angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Plan in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Cardio-Blöcke nur fremd geändert
- **GIVEN** das Telefon hat den Plan „Push“ offline in „Push A“ umbenannt, und der Assistent hat einen Cardio-Block angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** heißt der Plan „Push A“ und enthält den neuen Cardio-Block, ohne Konflikt

### Requirement: Puls im Krafttraining in Protokoll 14

Trainings MUST Protokoll 14 verlangen, weil Training und Satz die Pulsreihe, ihre Quelle und die Satzzeit tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Trainings MUST mit `upgrade_required` enden, ohne dass die App die Ressource erhält oder offene Änderungen verliert. Trainings ohne die neuen Felder MUST gültig bleiben. Speichert eine App ein Training ohne Pulsangaben, MUST der Server die gespeicherte Reihe behalten.

#### Scenario: App mit Protokoll 13 nach dem Update des Servers
- **GIVEN** ein Konto mit Trainings und eine App mit Protokoll 13
- **WHEN** sie abruft, sich registriert oder eine Trainingsänderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox der App

#### Scenario: Altes Training ohne Puls
- **GIVEN** ein vor dem Update gespeichertes Training ohne Pulsreihe und ohne Satzzeiten
- **WHEN** eine App mit Protokoll 14 es abruft und unverändert speichert
- **THEN** nimmt der Server es an, und es bleibt ohne Pulsreihe und Satzzeiten

#### Scenario: Pulsreihe und Satzzeit im Sync
- **GIVEN** ein auf dem iPhone beendetes Training mit Pulsreihe, Quelle und Satzzeiten
- **WHEN** die App synchronisiert und ein zweites Gerät abruft
- **THEN** hat das zweite Gerät dieselbe Reihe, dieselbe Quelle und dieselben Satzzeiten

#### Scenario: Ungültige Pulsreihe
- **GIVEN** eine App sendet ein Training mit Intervall 0, einem Pulswert von 300 oder mehr Pulswerten, als 24 Stunden im Intervall ergeben
- **WHEN** der Server die Änderung prüft
- **THEN** lehnt er sie mit einem Validierungsfehler ab und speichert nichts

### Requirement: Gespeicherte Lebensmittel in Protokoll 13

`SavedFood` MUST Protokoll 13 verlangen und mit `saveSavedFood` (Anlegen, Ersetzen, Wiederherstellen) und `archiveSavedFood` idempotent je Mutation synchronisieren. Pull, Registrierung und Push einer älteren App für ein Konto mit gespeicherten Lebensmitteln MUST mit `upgrade_required` enden. Vergebener Barcode und erreichte Grenze MUST als Konflikt mit eigenem Code ankommen, den die App mit lokalem Stand festhält.

#### Scenario: App mit Protokoll 12 nach gespeichertem Lebensmittel
- **GIVEN** ein Gerät des Kontos mit Protokoll 13 hat „Skyr“ gespeichert
- **WHEN** eine App mit Protokoll 12 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 13 erhält „Skyr“

#### Scenario: Offline angelegt, geändert, archiviert und wiederhergestellt
- **GIVEN** die App legt offline „Skyr“ an, ändert die kcal, archiviert und stellt es wieder her
- **WHEN** das Gerät wieder online ist und die Mutation wiederholt gesendet wird
- **THEN** hat der Server „Skyr“ aktiv mit den geänderten kcal, das wiederholte Senden erzeugt keine weitere Version, und eine Neuinstallation zieht es vollständig

#### Scenario: Barcode-Konflikt bleibt sichtbar
- **GIVEN** das Telefon hat offline „Skyr Natur“ mit einem Barcode angelegt, den inzwischen der Assistent für „Skyr“ vergeben hat
- **WHEN** das Telefon synchronisiert
- **THEN** antwortet der Server mit 409 `saved_food_barcode_taken`, „Skyr Natur“ bleibt lokal erhalten und steht mit „Lokalen Stand erzwingen“ in der Konfliktliste

### Requirement: Gespeicherte Lebensmittel zusammenführen

Für gespeicherte Lebensmittel MUST die App fremde Änderungen je Feld zusammenführen, die Werte je 100 g je Nährwert; Portionen und Barcodes gelten je als ein Wert. Archiviert nur die fremde Seite, während eigene Änderungen warten, MUST es ein Konflikt sein. Ein Archivieren MUST nie mit einem wartenden Anlegen oder wartenden Änderungen verschmelzen; abweichend von „Ein wartender Stand je Ressource“, „Fremde Änderungen zusammenführen“ und „Lokalen Stand erzwingen“ warten dann zwei Einträge.

#### Scenario: Verschiedene Felder
- **GIVEN** das Telefon hat offline den Namen von „Skyr“ geändert, und der Assistent hat die Portionen ersetzt
- **WHEN** das Telefon synchronisiert
- **THEN** stehen beide Änderungen im Lebensmittel, ohne Konflikt

#### Scenario: Archivieren nach wartender Änderung
- **GIVEN** das Telefon hat offline die kcal von „Skyr“ geändert
- **WHEN** der Nutzer „Skyr“ danach archiviert
- **THEN** warten die Änderung und das Archivieren als zwei Einträge, und der Server erhält beide

#### Scenario: Lokalen Stand erzwingen nach Archivieren
- **GIVEN** die kcal-Änderung und das Archivieren von „Skyr“ warten, und die Änderung steht in der Konfliktliste
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt
- **THEN** erhält der Server erst die geänderten kcal und danach das Archivieren

#### Scenario: Fremde Änderung nach Ändern und Archivieren
- **GIVEN** das Telefon hat offline eine Portion von „Skyr“ geändert und „Skyr“ danach archiviert, und der Assistent hat es umbenannt
- **WHEN** das Telefon synchronisiert
- **THEN** erhält der Server erst die Portion mit dem neuen Namen und danach das Archivieren

#### Scenario: Beide Seiten archivieren
- **GIVEN** das Telefon hat offline eine Portion von „Skyr“ geändert und „Skyr“ danach archiviert, und der Assistent hat es ebenfalls archiviert
- **WHEN** das Telefon synchronisiert
- **THEN** entsteht kein Konflikt, und der Server hat „Skyr“ archiviert mit der geänderten Portion

#### Scenario: Barcodes von beiden Seiten geändert
- **GIVEN** das Telefon hat einen Barcode ergänzt, und der Assistent hat einen anderen ergänzt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Lebensmittel in der Konfliktliste mit lokalem und Serverstand

### Requirement: Energie je Einheit in Protokoll 15

Trainings und Cardio-Einheiten MUST Protokoll 15 verlangen, weil sie `energyKcal`, `energyMethod` und `energyAlgorithm` tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit diesen Ressourcen MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Einheiten ohne die neuen Felder MUST gültig bleiben.

#### Scenario: App mit Protokoll 14
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 14
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Energie im Sync
- **GIVEN** ein auf dem iPhone beendetes Krafttraining mit 200 kcal Methode `met`
- **WHEN** die App synchronisiert und ein zweites Gerät abruft
- **THEN** hat das zweite Gerät dieselbe Energie, Methode und denselben Algorithmus

### Requirement: Energie im Sync prüfen

Der Server MUST Bereich (0–20 000), Methode und das gemeinsame Setzen von Energie und Methode prüfen und gültige Client-Werte unverändert übernehmen. Energie ohne Methode MUST die Migrationsregel erhalten. Die Migration MUST vorhandener Cardio-Energie `imported` bei Quelle `healthKit`, sonst `manual` geben; Einheiten ohne Energie bleiben leer.

#### Scenario: Ungültige Energie
- **GIVEN** eine App sendet eine Methode `guess`, 25 000 kcal oder eine Methode ohne Energie
- **WHEN** der Server die Änderung prüft
- **THEN** lehnt er sie mit einem Validierungsfehler ab

#### Scenario: Vorhandene Cardio-Energie
- **GIVEN** vor der Migration eine importierte Einheit mit 412 kcal und eine Gainer-Einheit mit 300 kcal von Hand
- **WHEN** die Migration läuft
- **THEN** hat die erste Methode `imported` und die zweite `manual`

### Requirement: Strecke der Einheit in Protokoll 18

Cardio-Einheiten MUST Protokoll 18 verlangen, weil sie `trackRecorded`, `elevationGainM`, `elevationLossM`, `splits` und `bestEfforts` tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Cardio-Einheiten MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Ein Speichern ohne `trackRecorded` MUST die gespeicherten Streckenfelder behalten; einmal gespeicherte Streckenfelder sind unveränderlich.

#### Scenario: App mit Protokoll 17
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 17
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Notiz ändern behält Splits
- **GIVEN** eine Einheit mit Strecke, Splits und Bestzeiten
- **WHEN** eine Änderung nur der Notiz ohne `trackRecorded` ankommt
- **THEN** behält der Server Splits, Höhe, Bestzeiten und `trackRecorded`

### Requirement: Nachgetragene Cardio-Einheiten in Protokoll 17

Cardio-Einheiten MUST Protokoll 17 verlangen, weil sie die Herkunft `manual` und den Ø-Puls `averageHeartRateBpm` tragen können; eine ältere App hielte `manual` für eine eigene Aufzeichnung, exportierte sie nach Apple Health und verlöre beim Speichern den Ø-Puls. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Cardio-Einheiten MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Die App MUST beide Felder beim Speichern erhalten.

#### Scenario: App mit Protokoll 16
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 16
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Notiz einer nachgetragenen Einheit ändern
- **GIVEN** eine nachgetragene Einheit mit Ø-Puls 140 ist auf dem iPhone
- **WHEN** der Nutzer in der App die Notiz ändert und synchronisiert
- **THEN** behält die Einheit auf dem Server `source` `manual`, den App-Namen und Ø-Puls 140

### Requirement: Intervall-Vorlagen in Protokoll 19

`CardioTemplate` MUST Protokoll 19 verlangen und mit `saveCardioTemplate` (Anlegen mit Basis 0 und vollständiges Ersetzen) und `deleteCardioTemplate` idempotent je Mutation synchronisieren. Pull, Registrierung und Push einer älteren App für ein Konto mit Vorlagen MUST mit `upgrade_required` enden, ohne dass offene Änderungen verloren gehen. Die App MUST den Typ erzwingbar führen, weil die Mutation den ganzen Stand trägt.

#### Scenario: App mit Protokoll 18 nach einer Vorlage
- **GIVEN** ein Gerät des Kontos mit Protokoll 19 hat „Schwelle 3×10“ gespeichert
- **WHEN** eine App mit Protokoll 18 desselben Kontos abruft, sich registriert oder eine Vorlage sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, die App behält ihre offenen Änderungen, und eine App mit Protokoll 19 erhält „Schwelle 3×10“

#### Scenario: Offline angelegt, geändert und gelöscht
- **GIVEN** die App legt offline „Schwelle 3×10“ an und ändert danach ihren Namen
- **WHEN** das Gerät wieder online ist
- **THEN** wartet genau ein Eintrag mit dem neuen Namen, der Server legt die Vorlage einmal an, und ein Löschen danach entfernt sie und schreibt eine Löschmarke in den Änderungsfeed

#### Scenario: Lokalen Stand erzwingen
- **GIVEN** die Änderung von „Schwelle 3×10“ steht wegen `stale_base_version` in der Konfliktliste
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt
- **THEN** sendet die App den ganzen lokalen Stand auf die aktuelle Server-Version

### Requirement: Intervall-Vorlagen zusammenführen

Für Intervall-Vorlagen MUST die App fremde Änderungen je Feld zusammenführen: `name` je Feld, `phases` als ein Wert, weil Phasen keine IDs haben. Ändern beide Seiten dasselbe Feld verschieden, MUST es ein Konflikt sein. Löscht die fremde Seite eine Vorlage mit wartender eigener Änderung, MUST es ein sichtbarer Konflikt sein; nichts geht still verloren.

#### Scenario: Name und Phasen von verschiedenen Seiten
- **GIVEN** der Assistent benennt „Schwelle“ in „Schwelle 3×10“ um, während das Telefon offline ihre Phasen ändert
- **WHEN** das Telefon synchronisiert
- **THEN** stehen der neue Name und die neuen Phasen ohne Konflikt auf dem Server und in der App

#### Scenario: Beide ändern den Namen
- **GIVEN** der Assistent benennt „Schwelle“ in „Schwelle A“ um, das Telefon offline in „Schwelle B“
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint „Schwelle B“ in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Fremdes Löschen gegen eigene Änderung
- **GIVEN** der Assistent löscht „Schwelle“, während das Telefon offline ihre Phasen ändert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint „Schwelle“ in der Konfliktliste, und die geänderten Phasen bleiben lokal erhalten, bis der Nutzer entscheidet

### Requirement: Ausnahmen vom Zusammenführen fremder Änderungen

Abweichend von „Fremde Änderungen zusammenführen“ MUST die App Körperziele und Cardio-Einheiten nicht zusammenführen. Trifft eine fremde Änderung auf eine wartende lokale Änderung derselben Cardio-Einheit, MUST sie ein sichtbarer Konflikt mit lokalem und Serverstand bleiben. Ändert sich das aktive Körperziel, während ein lokal gesetztes Ziel wartet, MUST das wartende Ziel ein sichtbarer Konflikt bleiben; einen Serverstand hat es nicht, weil der Server es noch nicht kennt.

#### Scenario: Cardio-Einheit von beiden Seiten
- **GIVEN** das Telefon hat die Notiz einer Cardio-Einheit offline geändert, und der Assistent hat danach mit `update_cardio_session` die Distanz geändert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint die Einheit in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Körperziel von beiden Seiten
- **GIVEN** das Telefon hat offline ein neues Körperziel gesetzt, und der Assistent hat danach mit `set_body_goal` ein anderes aktiviert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das offline gesetzte Körperziel in der Konfliktliste, ohne Serverstand

### Requirement: Laufband im Sync

`CardioSession`, `TrainingPlan` und `Workout` MUST `SyncProtocol.TreadmillVersion` verlangen, weil sie die Sportart `Treadmill` und `CardioSession` zusätzlich `inclinePercent` tragen. Pull, Registrierung und Push einer älteren App für ein Konto mit Cardio-Einheiten, Plänen oder Trainings MUST mit `upgrade_required` enden, ohne den Cursor zu überspringen und ohne offene Änderungen zu verlieren. Diese Version MUST `Treadmill` und `inclinePercent` verlustfrei übertragen.

#### Scenario: Ältere App
- **GIVEN** ein Konto mit einer Laufband-Einheit mit 2,0 % und einem Plan mit Cardio-Block „Laufband“
- **WHEN** eine App mit `TreadmillVersion` − 1 abruft, sich registriert oder eine Einheit sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und der Cursor bleibt vor dem ersten nicht unterstützten Batch

#### Scenario: Aktuelle App
- **GIVEN** dasselbe Konto
- **WHEN** eine App mit `TreadmillVersion` abruft und die Einheit unverändert wieder speichert
- **THEN** erhält sie `Treadmill` mit 2,0 % und den Block „Laufband“, und die Steigung bleibt erhalten

### Requirement: Erholungswerte im Sync

`DailyRecoveryDay` SHALL erst ab dem Protokoll `SyncProtocol.DailyRecoveryVersion` geliefert und angenommen werden; ältere Apps MUST `upgrade_required` erhalten. Die ID MUST je Konto und Tag fest sein, damit mehrere Geräte denselben Tag schreiben. Fremde und wartende Änderungen eines Tages MUST je Feld zusammengeführt werden.

#### Scenario: Ältere App nach Erholungswerten
- **GIVEN** ein Gerät des Kontos hat Erholungswerte gespeichert
- **WHEN** eine App mit dem Protokoll davor zieht
- **THEN** hält der Server vor dieser Änderung an oder antwortet mit `upgrade_required`, und der Cursor überspringt nichts

#### Scenario: Zwei Geräte am selben Tag
- **GIVEN** auf dem Server liegt für heute der Schlaf, und ein zweites Gerät hat offline nur den Ruhepuls desselben Tages gespeichert
- **WHEN** es synchronisiert
- **THEN** gibt es einen Tag mit beiden Werten und keinen Konflikt

### Requirement: Dauer und Strecke im Sync

Trainings und eigene Übungen SHALL erst ab dem Protokoll `SyncProtocol.TimedSetsVersion` geliefert und angenommen werden; ältere Apps MUST dafür `upgrade_required` erhalten und behalten ihre wartenden Änderungen. Werte, die nicht zum Übungstyp passen, speichert der Server, ohne sie zu rechnen.

#### Scenario: Ältere App
- **GIVEN** eine App mit dem Protokoll davor hat ein geändertes Training in der Warteschlange
- **WHEN** sie synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, kein Satz verliert Werte, und die Änderung bleibt bis zum Update erhalten

### Requirement: Dauer und Strecke beim Zusammenführen

Beim Zusammenführen fremder Änderungen MUST Dauer und Strecke wie Gewicht und Wiederholungen zu den Sätzen ihrer Übung gehören: Ändert nur eine Seite die Sätze, gilt ihr Stand; ändern beide sie, entsteht ein sichtbarer Konflikt.

#### Scenario: App ändert die Strecke, der Assistent den Titel
- **GIVEN** ein Training mit Farmer's Walk, 32 kg und 30 m
- **WHEN** das Telefon offline die Strecke auf 40 m und der Assistent den Titel ändert
- **THEN** hat das Training nach dem Sync den neuen Titel und der Satz 32 kg und 40 m

#### Scenario: App und Assistent ändern denselben Satz
- **GIVEN** ein Satz Farmer's Walk mit 32 kg und 30 m
- **WHEN** das Telefon offline die Strecke und der Assistent die Dauer ändert
- **THEN** zeigt die App einen Konflikt, und keine der beiden Änderungen geht still verloren

### Requirement: Pausen und frühere Wochenziele im Sync

Der Rhythmus SHALL Pausen und frühere Wochenziele tragen und erst ab dem Protokoll `SyncProtocol.TrainingBreaksVersion` geliefert und angenommen werden; ältere Apps MUST dafür `upgrade_required` erhalten und behalten ihre wartenden Änderungen. Beim Zusammenführen MUST die Liste der Pausen und die der früheren Wochenziele je als ein Wert gelten. Der Server MUST überlappende, ungeordnete oder mehr als 200 Pausen ablehnen.

#### Scenario: Ältere App
- **GIVEN** eine App mit dem Protokoll davor hat ein übersprungenes Training in der Warteschlange
- **WHEN** sie synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, keine Pause geht verloren, und die Änderung bleibt bis zum Update erhalten

#### Scenario: Pause und übersprungenes Training
- **GIVEN** das Telefon hat offline ein Training übersprungen, und der Assistent hat danach eine Pause eingetragen
- **WHEN** das Telefon synchronisiert
- **THEN** hat der Rhythmus auf dem Server und in der App beides, und es bleibt kein Konflikt

#### Scenario: Pausen von beiden Seiten
- **GIVEN** das Telefon hat offline eine Pause im Juni eingetragen, und der Assistent hat danach eine im Juli eingetragen
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste

### Requirement: Körpermaße im Sync

`BodyMeasurementDay` SHALL erst ab dem Protokoll `SyncProtocol.BodyMeasurementsVersion` geliefert und angenommen werden; ältere Apps MUST `upgrade_required` erhalten und ihren Stand behalten. Die App MUST die ID je Konto und Tag fest bilden. Wartende und fremde Änderungen eines Tages MUST je Maß zusammengeführt werden; ein bewusst geleertes Maß gilt dabei als Änderung.

#### Scenario: Ältere App nach einer Messung
- **GIVEN** ein Gerät des Kontos hat eine Messung gespeichert
- **WHEN** eine App unter `SyncProtocol.BodyMeasurementsVersion` synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, und die App behält ihre lokalen Daten

#### Scenario: Zwei Geräte messen am selben Tag
- **GIVEN** Gerät A hat die Taille und Gerät B offline die Hüfte desselben Tages erfasst
- **WHEN** beide synchronisieren
- **THEN** enthält der Tag beide Maße

#### Scenario: Assistent und Gerät am selben Tag
- **GIVEN** der Assistent hat die Taille eingetragen und das Gerät offline die Hüfte desselben Tages
- **WHEN** das Gerät synchronisiert
- **THEN** gibt es genau einen Tag mit beiden Maßen und keinen Konflikt

#### Scenario: Maß geleert, anderes Maß fremd geändert
- **GIVEN** ein synchronisierter Tag mit Taille und Hüfte
- **WHEN** das Gerät offline die Taille leert und ein anderes Gerät die Hüfte ändert
- **THEN** ist die Taille nach dem Sync leer und die Hüfte hat den fremden Wert
