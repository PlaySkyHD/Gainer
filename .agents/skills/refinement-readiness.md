# Refinement, Design und Umsetzungsbereitschaft

Gemeinsamer Vertrag für Refinement, Readiness-Preflight und Issue-Implementierung; eine Referenz, kein Skill-Aufruf.

## Ziel der Refinement-Übergabe

Refinement zielt standardmäßig auf einen vollständig veröffentlichten, agentisch ausführbaren Auftrag. Nach bestätigter Bereitschaft lautet die Empfehlung `$deliver-issue <nummer> --mode agentic`. Nur eine ausdrückliche menschliche Vorgabe für die Übergabe, etwa „nur bis Hybrid refinen“ oder `--handoff hybrid`, begrenzt sie auf Hybrid. `--mode hybrid` steuert ausschließlich die Klärung und ist auch bei ausdrücklicher Angabe keine Hybrid-Übergabevorgabe. Von Workflows durchgereichte oder standardmäßig verwendete Modi sind ebenfalls kein menschlicher Wunsch für das Übergabeziel.

Klärungsmodus und Übergabeziel getrennt behandeln: Das interaktive Refinement darf fachliche Fragen klären; daraus folgt keine Hybrid-Delivery. Ein ausdrücklich agentischer Klärungsauftrag bleibt ohne interaktive Antwortschleife. Offene materielle Fragen oder fehlende Belege verhindern die Bereitschaft, statt eine automatische Hybrid-Empfehlung auszulösen. Auch eine ausdrücklich gewünschte Hybrid-Übergabe benötigt dasselbe vollständige initiale Design; sie ist keine geringere Refinement-Tiefe.

## Designphase im Refinement

Nach Explore und fachlicher Klärung die Lösung vor der Übergabe ausarbeiten. Umfang proportional zur Änderung: Eine kleine Korrektur braucht wenige konkrete Sätze; ein Feature braucht zusammenhängendes fachliches und technisches Design. Routineentscheidungen zu lokalen Variablen oder Hilfsfunktionen bleiben dem Implementierungsagenten überlassen.

Im Issue oder dauerhaft verlinkten, zugänglichen Artefakten festhalten:

- Problem/Nutzen, belegtes Ist und gewünschtes Soll, In-/Out-of-Scope und beobachtbare Akzeptanzkriterien.
- Bei Bug-Issues die Nachstellung mit `origin/main`-SHA festhalten: bevorzugt ein roter Test oder eine Testskizze (Datei, Aufbau, erwartet/beobachtet), sonst Codebeleg (Datei:Zeile) mit Auslöser. Alle Leser und Schreiber der betroffenen Daten aufzählen, nicht nur die gemeldete Stelle. Lässt sich der Fehler nicht nachstellen, das mit SHA festhalten und `already-done` vorschlagen.
- Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab (etwa restic, pg_restore, Docker Compose), dieses vor dem Festschreiben belegen: kurzer Lauf in einem Container (Befehl, Version, Ausgabe) oder Doku-Stelle mit Version. Gilt für jedes Issue, nicht nur für Bugs. Lässt sich das Verhalten nicht belegen, bleibt es eine offene Frage: nicht `ready`, nicht „vom Implementierer zu belegen“. GitHub-Doku zuerst aus der Quelle lesen, da gerenderte docs.github.com-Seiten beim Abruf oft abgeschnitten sind: `gh api -X GET search/code -f q='"<zitat>" repo:github/docs'` mit kurzem Zitat ohne Formatierung (die Suche vergleicht den Markdown-Quelltext), dann `gh api repos/github/docs/contents/<pfad> --jq .content | base64 -d`. Apple-Entwicklerdoku (`developer.apple.com/documentation/<pfad>`) liefert gerendert oft nur den Titel; stattdessen `curl -s --max-time 20 https://developer.apple.com/tutorials/data/documentation/<pfad>.json` lesen. Unterschemas liegen unter `<pfad>/<name>-data.dictionary.json`, Pflichtfelder und erlaubte Werte stehen in `primaryContentSections[].items[]` (`required`, `attributes[kind=allowedValues]`).
- Ist ein Akzeptanzkriterium erst nach dem Merge prüfbar (etwa ein neuer `workflow_dispatch`-Workflow, den GitHub nur vom Default-Branch startet), es als **Nachweis nach Merge** mit Befehl, erwartetem Ergebnis und Vorgehen bei Fehlschlag festhalten. Der Nachweis prüft nur; deployt, veröffentlicht oder ändert er Daten, braucht er einen gesonderten Auftrag (Regel in `merge-pull-request`). Alles andere vor dem Merge prüfen.
- Gewählte Lösung mit Begründung und wesentlichen verworfenen Alternativen, betroffene Komponenten und Schnittstellen, Datenfluss sowie relevante Datenmodell-/Migrations-, Offline-/Sync- und Sicherheitsentscheidungen. Nicht betroffene Bereiche müssen kein künstliches Design erhalten.
- Bei UI-Entscheidungen Nutzerablauf und relevante Zustände, etwa leer, Laden, Erfolg, Fehler, Abbruch, Tastatur und große Schrift. Bei räumlich oder interaktiv unklarer Gestaltung eine passende Skizze, einen Ablauf oder eine bestehende Designreferenz ergänzen. Apple-Design- und Motion-Erkenntnisse aus den zuständigen Skills übernehmen.
- Geordnete Umsetzungsschritte mit betroffenen Bereichen, Voraussetzungen und Prüfungen zu den Akzeptanzkriterien. Native blocked-by-/Sub-Issue-Beziehungen samt Reihenfolge; jedes zu liefernde Sub-Issue braucht eigene Bereitschaft.
- Entschiedene materielle Fragen und verbleibende Blocker. Keine offene wesentliche Produkt-/Designfrage als stillschweigende Agent-Annahme kaschieren.

Die Designphase implementiert nichts. OpenSpec-Proposal und Tasks werden später vor Code aus diesem Design abgeleitet; sie dürfen fehlendes initiales Refinement nicht ersetzen. Ein bereits passender Change wird referenziert und wiederverwendet. Das Refinement nennt die Ziel-Capability des späteren Changes, bei Betriebsthemen `operations`. „Kein OpenSpec-Change“ ist keine zulässige Refinement-Entscheidung; Regel: Abschnitt „OpenSpec“ in [code-review.instructions.md](../instructions/code-review.instructions.md).

## Paketprüfung gemeinsam refineter Issues

Gilt, wenn ein Refinement-Auftrag mehrere Issues gemeinsam refined, etwa eine vereinbarte Auswahl, eine Folge-Issue-Queue oder einen Parent mit Sub-Issues. Bevor eines davon `refined=true` oder `ready` erhält, prüft der Agent die zurückgelesenen Fassungen aller Issues des Pakets einmal zusammen:

1. **Widersprüche:** Keine Größe, Regel, Reihenfolge oder Zuständigkeit ist in zwei Issues unterschiedlich festgelegt. Eine spätere Ergänzung ersetzt die ältere Vorgabe, statt neben ihr zu stehen.
2. **Gemeinsame Datenverträge und Defaults:** Felder, Formate, Mutationen und Schnittstellen, die ein Issue liefert und ein anderes nutzt, sind im liefernden Issue genau einmal festgelegt, mit Eingaben, Standardwerten und Leeren/NULL. Das nutzende Issue verlangt nichts, was der Vertrag nicht bietet.
3. **Randfälle und Rundung:** Jede Formel für jeden zulässigen Zweig und Grenzwert durchrechnen (Nenner 0, exakt erreichte Schwellen, negative Werte), Beispielzahlen nachrechnen, Rundung in allen Implementierungen gleich.
4. **Alte Clients, Offline und Retry:** Ältere App-Versionen, Offline-Queue, Wiederholung, mehrere Geräte und Kontowechsel verlieren oder überschreiben keine Daten.
5. **Größenlimits und Agent-Tools:** Gemeinsame Grenzen gelten in allen Issues gleich; MCP-Tools ziehen mit, wenn sich App-Verhalten ändert.
6. **Abhängigkeiten, Prüfungen und geteilte Dateien:** Nutzt ein Issue eine Leistung eines anderen Paket-Issues, ist das eine native harte Voraussetzung über [link-issue-relations](link-issue-relations/SKILL.md), ohne Zyklen. Keine Fallbacks „falls vorhanden“, übersprungenen Tests oder Starts auf ungemergten Branches für geplante Leistungen. Empfohlene Reihenfolge wegen geteilter Dateien oder Specs getrennt von harten Voraussetzungen festhalten. Zurückgestellte Issues und externe Startbedingungen benennen.

Befunde an der maßgeblichen Stelle einarbeiten, also im Issue, das den Vertrag liefert oder die Entscheidung besitzt. Widersprechende ältere Vorgaben in allen Paket-Issues entfernen oder durch einen Verweis ersetzen. Geänderte Issues erneut prüfen, veröffentlichen und zurücklesen, dann die Paketprüfung für die betroffenen Issues wiederholen. Eine offene materielle Frage gilt für jedes betroffene Issue des Pakets.

Der Abschluss nennt die geprüften Issues mit Änderungsstand, gefundene Widersprüche und Korrekturen, harte Voraussetzungen getrennt von empfohlener Reihenfolge sowie externe Startbedingungen. Die Prüfdimensionen werden nicht in die Issues kopiert. Eine geprüfte Planung ist kein Nachweis einer fehlerfreien Implementierung. Ein einzelnes Issue ohne gemeinsam refinete Nachbarn braucht keine Paketprüfung.

## Readiness-Nachweis

`refined=true` erst nach vollständiger Klärung einschließlich Design und Veröffentlichung mit anschließendem Rücklesen ausgeben, bei gemeinsam refineten Issues zusätzlich nach bestandener Paketprüfung. Die Übergabe enthält Issue-URL, gelesenen Änderungsstand, Design-/Kontextquellen, Bereitschaftsbegründung, Akzeptanzkriterien, Umsetzung/Prüfplan und offene Abhängigkeiten. Sie muss ohne Zugriff auf den vorherigen Chat verständlich sein. Ein rein lesend erstellter Entwurf gilt noch nicht als veröffentlichte Delivery-Übergabe.

`ready` zusätzlich nur bei aktuell erfüllten Voraussetzungen ausgeben; sonst fachlich refined, aber `blocked-by-dependency`. Todo oder ein Refined-Label allein ist kein Nachweis. Vorhandene gleichwertige Inhalte akzeptieren, ohne starre Überschriften oder eine neue Marker-Version zu erzwingen.

Delivery liest den aktuellen Issue-Stand einschließlich Kommentaren und prüft diesen Vertrag gegen die aktuelle Zielbasis. Fehlende materielle Inhalte ergeben **in beiden Modi** `blocked-needs-refinement`, mit konkreten Lücken und Empfehlung zum Refinement in einer separaten Session; vor Claim, Worktree oder Implementierung stoppen. Nicht innerhalb von Delivery explorieren, Design nachholen oder still neue Produktentscheidungen treffen. Materielle neue Informationen erfordern eine erneute Bewertung; reine Metadatenänderungen invalidieren ein weiterhin passendes Design nicht automatisch.

Nach bereitem Start dürfen neue wesentliche Fragen auftreten: Hybrid klärt sie und hält abhängige Umsetzung an; Agentic blockiert mit Evidenz und Wiederaufnahmepunkt. Vollständiges Refinement beseitigt bekannte Lücken, verspricht aber keinen Ablauf ohne neue Erkenntnisse.
