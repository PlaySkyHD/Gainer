## ADDED Requirements

### Requirement: Ablauf in der Timerleiste

Ist die Pause abgelaufen, SHALL die Timerleiste „Pause vorbei“ als Text zeigen und VoiceOver es ansagen; der Zustand darf nicht nur über die Farbe erkennbar sein. Der Countdown der Leiste SHALL für VoiceOver ein Button „Pausentimer M:SS, Timer öffnen“ sein.

#### Scenario: Pause läuft ab
- **GIVEN** eine laufende Pause mit 0:01
- **WHEN** sie abläuft
- **THEN** zeigt die Leiste „Pause vorbei“ und VoiceOver sagt „Pause vorbei“ an

### Requirement: Anpassen nur, solange es wirkt

In der großen Ansicht MUST „−15 s“ und „+15 s“ nach Ablauf deaktiviert sein, weil sie dann nichts ändern, und für VoiceOver „15 Sekunden weniger“ bzw. „15 Sekunden mehr“ heißen.

#### Scenario: Abgelaufene Pause verlängern
- **GIVEN** die Pause ist abgelaufen und die große Ansicht offen
- **WHEN** der Nutzer „+15 s“ betrachtet
- **THEN** ist der Button ausgegraut und für VoiceOver deaktiviert

### Requirement: Shortcuts bedienbar

Shortcut-Pillen und das Lösch-Minus der Shortcuts SHALL mindestens 44 pt groß sein. Das Umordnen der Shortcuts MUST für VoiceOver über die Aktionen „Nach oben“ und „Nach unten“ gehen.

#### Scenario: Shortcut mit VoiceOver verschieben
- **GIVEN** die Shortcuts 1:00 und 2:00
- **WHEN** VoiceOver bei 2:00 „Nach oben“ ausführt
- **THEN** steht 2:00 vor 1:00

