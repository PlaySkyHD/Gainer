## 1. Regeln

- [x] 1.1 `create-pull-request`: Schritte 3 und 4 um `startup_failure` und abgelehnten Rerun ergänzen, Wiederholung nach jedem Push festhalten. Prüfung: Concurrency-Hinweis bleibt gültig, kein Widerspruch zu Schritt 1 und 2.
- [x] 1.2 `file-pr`, Abschnitt „Submit“: dieselbe Regel kurz mit Dispatch-Befehl. Prüfung: `python3 scripts/check_skill_layers.py` ohne neue Skill-Abhängigkeit.
- [x] 1.3 `pr-delivery` Schritt 5: Prüfung am neuen Head schließt Issue linkage nach create-pull-request ein.

## 2. Validierung

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills` und `openspec validate --strict` grün; Change im selben PR archivieren und `openspec validate --specs --strict` grün.
