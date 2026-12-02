## Kontext

Issue #430 schlug ursprünglich einen neuen Skill `refine-issues` und ein Skript `scripts/refine-issues.py` vor. Der Delivery-Preflight vom 2. Dezember 2026 zeigte, dass `orchestrate-issues` nicht mehr existiert und `refinement`, `refine-issue`, `link-issue-relations` und `refinement-readiness.md` den Ablauf inzwischen abdecken ([Kommentar](https://github.com/PlaySkyHD/Gainer/issues/430#issuecomment-7330503412)). Offen blieb nur die gemeinsame Prüfung mehrerer gemeinsam refineter Issues. Der Nutzer hat entschieden ([Kommentar](https://github.com/PlaySkyHD/Gainer/issues/430#issuecomment-7337439920)):

1. Die Paketprüfung wird ein Schritt in `refinement` und eine Regel in `refinement-readiness.md`, kein neuer Skill.
2. `scripts/refine-issues.py` wird nicht gebaut. Der einzige geplante Nutzer #431 ist ohne das Skript erledigt.
3. Der Trockenlauf wird in diesem Change dokumentiert.

## Entscheidungen

- **Regel einmal definieren.** Prüfdimensionen, Umgang mit Befunden und Abschlussangaben stehen nur in `refinement-readiness.md`, Abschnitt „Paketprüfung gemeinsam refineter Issues“. `refinement` verweist in einem eigenen Schritt darauf. Die Dimensionen werden nicht in Issues kopiert.
- **Prüfung über die zurückgelesenen Fassungen.** Geprüft wird der veröffentlichte Stand aller Paket-Issues, nicht der Chat-Entwurf. So fallen auch spät angehängte Ergänzungen auf, die ältere Vorgaben im selben oder einem anderen Issue nicht ersetzt haben.
- **Befunde an der maßgeblichen Stelle.** Das Issue, das einen Vertrag liefert, erhält die Entscheidung; nutzende Issues verweisen darauf. Widersprechende ältere Sätze werden entfernt, nicht überschrieben durch einen Anhang.
- **Keine Werkzeugautomatik.** Zurückschreiben mit Schutz fremder Änderungen und Rücklesen deckt `refinement` Schritt 7 ab; native Abhängigkeiten samt Zyklenprüfung `link-issue-relations`. Fachliche Formeln und Widersprüche in Freitext kann ein Skript nicht allgemein entscheiden.
- **Kein Versprechen fehlerfreier Umsetzung.** Eine bestandene Paketprüfung beseitigt bekannte Lücken; unbekannte Implementierungsprobleme bleiben möglich (Readiness-Nachweis, letzter Absatz).

## Trockenlauf mit den Beispielen aus #430

Quelle ist die Bearbeitungshistorie der Issue-Bodies (GraphQL `userContentEdits`). Die Issues wurden am 30. November 2026 zwischen 20:45 und 20:53 UTC als vorbereitet veröffentlicht und zwischen 21:15 und 21:28 UTC korrigiert. Die Prüfnummern beziehen sich auf die Liste in `refinement-readiness.md`. Für jedes Beispiel steht, welche Prüfung den Befund an der ersten veröffentlichten Fassung gefunden hätte.

| Beispiel | Erste Fassung (Zitat) | Befund | Prüfung, die ihn findet | Korrektur |
| --- | --- | --- | --- | --- |
| #420 | „`expected = adjustmentKcal · 7 / Energiedichte` … Energiedichte 5.500 bei Zunahme, 7.700 bei Abnahme, 0 bei Halten.“ | Division durch null für das Ziel Halten. | 3 (jede Formel für jeden zulässigen Zielwert durchrechnen): Der Zweig Halten setzt den Nenner auf 0. | 21:15 UTC: Dichte 7.700 bei Halten, `expected = 0` direkt gesetzt, eigener Abschnitt „Halten und wiederholte Anpassungen“ mit nachgerechnetem Beispiel. |
| #420 (Nebenbefund) | „Braucht #419 und #416 und #418 gemerged.“ | Die Ergänzung „MCP-Gleichlauf“ erweitert Vorschau und Übernahme aus #417, die Abhängigkeitsliste nannte #417 nicht. | 5 (Agent-Tools/MCP im Gleichlauf) und 6 (jede genutzte Leistung eines anderen Issues ist harte Voraussetzung). | 21:15/21:28 UTC: „Zusätzliche Abhängigkeit: #417“, Liste auf #419, #416, #417, #418. |
| #413/#424 | #424: „Danach wird das Flag `personal-data-migrated` gesetzt.“ und „Werte im Profil haben immer Vorrang, etwa wenn ein anderes Gerät schon migriert hat.“ #413 lieferte nur die normale Profil-Mutation. | #424 verlangt ein Schreiben, das vorhandene Serverwerte nie überschreibt, #413 bot dafür keinen Mutationsmodus. Offline, Retry, Kontowechsel und bewusst geleerte Felder waren ungeregelt; das Flag wurde vor Serverbestätigung gesetzt. | 2 (gemeinsamer Datenvertrag: Produzent #413 muss den Modus definieren, den Nutzer #424 braucht; Defaults wie das nur angezeigte `Kg`) und 4 (zwei Geräte, Offline-Queue, Retry, Kontowechsel, kein Überschreiben). | 21:15 UTC: `fillMissingOnly` und `initializedFields` in #413 als maßgebliche Stelle; #424 schreibt nur darüber, Flag erst nach Serverbestätigung, eigener Abschnitt „Migration, Offline-Start und Kontowechsel“. |
| #66/#157 | #66: „Logik, Aufbewahrung und `forget --prune` bleiben gleich.“, der Drill „löscht die Datenbank“, Abhängigkeiten: „Keine.“ | #157 beschreibt, dass genau diese `restore.sh` immer scheitert und die Aufbewahrung nie aufräumt. Beide ändern `deploy/scripts/backup.sh` und `restore.sh`, ohne Abhängigkeit oder Reihenfolge. | 1 (#66 übernimmt eine Logik, die #157 als fehlerhaft festlegt) und 6 (geteilte Dateien, fehlende harte Voraussetzung, zurückgestellte Issues benennen). | 21:15 UTC: #66 „Braucht #157 gemerged“, eigenes Restore-Ziel `RESTORE_DATABASE`, Quelle wird nicht gelöscht; #157 „Festlegung zur Reihenfolge mit #66“. 21:23 UTC: beide als zurückgestellt markiert, zuerst #157, danach #66. |
| #415/#421 | #415: „Gibt es diese Cardio-Typen noch nicht (#421), entfällt der Abzug automatisch.“ und Testfall „sonst als übersprungenen Test mit Verweis auf #421 anlegen“; Start gestapelt auf dem ungemergten Branch von #414. | Eine im Paket geplante Leistung (#421 liefert `Walking` und `Running`) war als weiche Bedingung formuliert, der zugehörige Test überspringbar. | 6 (geplante Leistung ist harte Voraussetzung, keine Fallbacks oder übersprungenen Tests, keine gestapelten Starts). Nebenbefund durch 3: „`perWeek = Anzahl / 4`, auf eine Nachkommastelle gerundet“ macht aus einer Einheit in vier Wochen 0,3 statt 0,25. | 21:27 UTC: „Braucht #414 und #421 gemerged“, Testfall ist Pflicht, Rundung auf zwei Nachkommastellen, Abschnitt „Weitere feste Randfälle“. |

Ergebnis: Jeder der vier Beispielbefunde fällt unter mindestens eine Prüfung der Regel, und zwar an Text, der schon in der ersten veröffentlichten Fassung stand. Drei der vier Befunde (#413/#424, #66/#157, #415/#421) liegen zwischen zwei Issues und waren bei einer Einzelprüfung jedes Issues nicht zwingend sichtbar. #420 ist ein Einzelbefund, den Prüfung 3 auch ohne Paket findet; sein Nebenbefund zu #417 ist wieder ein Paketbefund.

## Nicht im Umfang

- Neuer Skill `refine-issues`, Skript `scripts/refine-issues.py`, Änderungen an Skill-Metadaten oder Aufrufkanten.
- Nachträgliche Änderung der Beispiel-Issues.
