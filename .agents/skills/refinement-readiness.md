# Refinement, Design und Umsetzungsbereitschaft

Gemeinsamer Vertrag für Refinement, Readiness-Preflight und Issue-Implementierung; eine Referenz, kein Skill-Aufruf.

## Designphase im Refinement

Nach Explore und fachlicher Klärung die Lösung vor der Übergabe ausarbeiten. Umfang proportional zur Änderung: Eine kleine Korrektur braucht wenige konkrete Sätze; ein Feature braucht zusammenhängendes fachliches und technisches Design. Routineentscheidungen zu lokalen Variablen oder Hilfsfunktionen bleiben dem Implementierungsagenten überlassen.

Im Issue oder dauerhaft verlinkten, zugänglichen Artefakten festhalten:

- Problem/Nutzen, belegtes Ist und gewünschtes Soll, In-/Out-of-Scope und beobachtbare Akzeptanzkriterien.
- Gewählte Lösung mit Begründung und wesentlichen verworfenen Alternativen, betroffene Komponenten und Schnittstellen, Datenfluss sowie relevante Datenmodell-/Migrations-, Offline-/Sync- und Sicherheitsentscheidungen. Nicht betroffene Bereiche müssen kein künstliches Design erhalten.
- Bei UI-Entscheidungen Nutzerablauf und relevante Zustände, etwa leer, Laden, Erfolg, Fehler, Abbruch, Tastatur und große Schrift. Bei räumlich oder interaktiv unklarer Gestaltung eine passende Skizze, einen Ablauf oder eine bestehende Designreferenz ergänzen. Apple-Design- und Motion-Erkenntnisse aus den zuständigen Skills übernehmen.
- Geordnete Umsetzungsschritte mit betroffenen Bereichen, Voraussetzungen und Prüfungen zu den Akzeptanzkriterien. Native blocked-by-/Sub-Issue-Beziehungen samt Reihenfolge; jedes zu liefernde Sub-Issue braucht eigene Bereitschaft.
- Entschiedene materielle Fragen und verbleibende Blocker. Keine offene wesentliche Produkt-/Designfrage als stillschweigende Agent-Annahme kaschieren.

Die Designphase implementiert nichts. OpenSpec-Proposal und Tasks werden später vor Code aus diesem Design abgeleitet; sie dürfen fehlendes initiales Refinement nicht ersetzen. Ein bereits passender Change wird referenziert und wiederverwendet.

## Readiness-Nachweis

`refined=true` erst nach vollständiger Klärung einschließlich Design und Veröffentlichung mit anschließendem Rücklesen ausgeben. Die Übergabe enthält Issue-URL, gelesenen Änderungsstand, Design-/Kontextquellen, Bereitschaftsbegründung, Akzeptanzkriterien, Umsetzung/Prüfplan und offene Abhängigkeiten. Sie muss ohne Zugriff auf den vorherigen Chat verständlich sein. Ein rein lesend erstellter Entwurf gilt noch nicht als veröffentlichte Delivery-Übergabe.

`ready` zusätzlich nur bei aktuell erfüllten Voraussetzungen ausgeben; sonst fachlich refined, aber `blocked-by-dependency`. Todo oder ein Refined-Label allein ist kein Nachweis. Vorhandene gleichwertige Inhalte akzeptieren, ohne starre Überschriften oder eine neue Marker-Version zu erzwingen.

Delivery liest den aktuellen Issue-Stand einschließlich Kommentaren und prüft diesen Vertrag gegen die aktuelle Zielbasis. Fehlende materielle Inhalte ergeben **in beiden Modi** `blocked-needs-refinement`, mit konkreten Lücken und Empfehlung zum Refinement in einer separaten Session; vor Claim, Worktree oder Implementierung stoppen. Nicht innerhalb von Delivery explorieren, Design nachholen oder still neue Produktentscheidungen treffen. Materielle neue Informationen erfordern eine erneute Bewertung; reine Metadatenänderungen invalidieren ein weiterhin passendes Design nicht automatisch.

Nach bereitem Start dürfen neue wesentliche Fragen auftreten: Hybrid klärt sie und hält abhängige Umsetzung an; Agentic blockiert mit Evidenz und Wiederaufnahmepunkt. Vollständiges Refinement beseitigt bekannte Lücken, verspricht aber keinen Ablauf ohne neue Erkenntnisse.
