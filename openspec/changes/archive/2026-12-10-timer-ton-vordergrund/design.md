# Design

## Context

Motivation siehe proposal.md. Der `RestTimerController` plant bei jedem Start eine Mitteilung mit dem gewählten Ton (`NativeTimerNotifications`, `content.sound`). Beim Ablauf bei geöffneter App zeigt `TimerNotificationDelegate` sie mit `[.banner, .sound, .list]`; der Controller gibt nur eine Haptik und spielt `alerts.playSound` nur ohne Mitteilungsberechtigung. `NativeTimerSounds.play` aktiviert `AVAudioSession` mit `.ambient` und gibt sie nie frei. Swift baut nur in der CI.

## Goals / Non-Goals

**Goals:**
- Bei geöffneter App genau ein hörbarer Ton bei Pausenende, auch im Stummmodus, bei Siri-Ankündigungen und neben Musik.
- Andere Audioquellen werden nicht beendet und nach dem Ton wieder laut.

**Non-Goals:**
- Kein geändertes Verhalten im Hintergrund, kein Fokus-Durchbruch, keine Änderung an Siri-Ankündigungen.

## Decisions

- **Ton im Vordergrund immer aus der App:** `_expire` ruft im Vordergrund sofort `alerts.playSound(soundId)` und die Haptik auf, ohne vorher die Berechtigung abzufragen. Die Prüfung entfällt, weil das Ergebnis den Ablauf nicht mehr ändert. Im Hintergrund (`_foreground == false`) spielt der Controller nichts; dort bleibt die Mitteilung das Tonsignal. Alternative „nur bei erkannter Siri-Ankündigung oder Stummmodus spielen“: verworfen, beides ist für Apps nicht verlässlich abfragbar.
- **Mitteilung im Vordergrund ohne Ton:** `presentationOptions` liefert für Timer-Kennungen `[.banner, .list]`, für Cardio-Kennungen weiter `[.banner, .sound, .list]`. So entsteht kein zweiter Ton, Banner und Vorlesen bleiben.
- **Audio-Session `TimerSoundSession`:** neue kleine Klasse in `NativeTimerSounds.swift` über dem Protokoll `TimerAudioSessionControlling` (von `AVAudioSession` per Extension erfüllt, in Tests ersetzbar). `activate()` setzt Kategorie `.playback`, Modus `.default`, Optionen `[.mixWithOthers, .duckOthers]`, aktiviert die Session und gibt eine fortlaufende Marke zurück. `release(_:)` deaktiviert mit `.notifyOthersOnDeactivation` nur, wenn die Marke noch die jüngste ist und die Session aktiv ist; ein abgelöster Ton gibt die Session des nächsten also nicht frei. `.playback` ist im Stummmodus hörbar; `.duckOthers` macht laufende Musik nur während des Tons leiser. Alternative `.ambient`: im Stummmodus stumm. Alternative `.playback` ohne Mischen: würde Musik beenden.
- **Freigabe nach dem Ton:** `NativeTimerSounds.play` erzeugt zuerst den Player und aktiviert erst danach die Session; scheitert der Player, bleibt ein noch laufender Ton samt Session unberührt. Player und Delegate (`AVAudioPlayerDelegate`) mit der Marke bleiben bis zum nächsten Ton. Ende oder Dekodierfehler rufen auf dem Main Actor `release(token)` auf; startet `play()` nicht, wird sofort freigegeben. Der Standardton „System“ bleibt bei `AudioServicesPlaySystemSound` ohne Session.
- **Ersatzton:** Weil die Mitteilung im Vordergrund keinen Ton mehr hat, spielt der Controller bei einem Fehler von `playSound` (Session belegt, Datei fehlt) ersatzweise `system`. Ist schon `system` gewählt oder der Timer beendet, entfällt der zweite Versuch. Alternative „Mitteilung behält `.sound`, wenn die App scheitert“: verworfen, weil der Delegate vor dem Ergebnis der App entscheidet.

## Risks / Trade-offs

- [Siri liest vor und die App spielt gleichzeitig den Ton] → Die Ansage wird nur kurz überlagert; der Nutzer hat beides ausdrücklich gewünscht.
- [Deaktivieren scheitert, solange ein anderer Player läuft] → `try?`; die nächste Aktivierung setzt die Kategorie neu. Cardio-Sprachausgabe und Timertöne laufen in getrennten Trainingsarten.
- [Geräteverhalten (Stummmodus, AirPods, Musik) ist nur am Gerät prüfbar] → XCTest prüft Kategorie, Optionen und Freigaberegel; die Hörprobe am Gerät steht nach dem Merge aus.
