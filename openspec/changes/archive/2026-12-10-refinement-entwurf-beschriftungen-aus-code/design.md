## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` 5ee9c6cc am 2026-12-10:

- `refinement-readiness.md` Z. 24 verlangt für neue sichtbare Elemente im Klärungsmodus hybrid einen gezeigten Entwurf und beschreibt seit #840 den bestätigten Entwurf als Text im Issue. Woher die Beschriftungen bestehender Bildschirme im Entwurf stammen, steht dort nicht. `git grep -n -i -E 'visuelle[nr]? Entwurf' origin/main -- .agents` trifft nur Z. 24.
- Der archivierte Change `2026-12-10-refinement-entwurf-als-text` (#840) nennt „keine Regel zu Beschriftungen bestehender Bildschirme (#846)“ als Non-Goal; #840 deckt den Punkt also nicht ab.
- Der vorgeschlagene Befehl liefert die Beschriftungen der im Issue genannten Bildschirme: in `apps/mobile/lib/ui/core/shell/mobile_shell.dart` `title: 'Mehr'` (Z. 347) und die Abschnittsköpfe `header: 'Über dich'` bis `header: 'Rechtliches'`, in `apps/mobile/lib/ui/features/cardio/cardio_settings_screen.dart` `header: 'Sprache'` (Z. 294), in `apps/mobile/lib/ui/features/cardio/cardio_start_sheet.dart` `title: 'Gerät'` (Z. 117 und 277), das dort `_activityType` wählt.
- Die Hauptspec `agent-workflows` regelt Zeigen und Bestätigen („Visueller Entwurf im hybrid-Refinement“) und die Textbeschreibung („Bestätigter Entwurf als Text im Issue“), nicht die Herkunft der Beschriftungen.

## Goals / Non-Goals

Goals: Ein Entwurf zeigt bestehende Bildschirme mit ihren echten Beschriftungen, bevor der Nutzer ihn bestätigt; neue Elemente sind davon unterscheidbar.

Non-Goals: keine Prüfung per Skript, ob ein Entwurf die Beschriftungen übernimmt; das bleibt Sorgfalt im Refinement und Urteil im Readiness-Preflight.

## Decisions

- **Ort: direkt nach „… eine bestehende Designreferenz ergänzen.“ und vor „Führt das Issue neue sichtbare Elemente ein …“.** So steht es im Issue. Die Regel gilt für jede Skizze und jeden visuellen Entwurf, nicht nur für den hybrid-Entwurf, und steht deshalb vor dessen Pflicht. Die Einfügung aus #840 liegt weiter hinten im Punkt und bleibt unverändert.
- **Wortlaut aus dem Issue.** Er ist knapp; #848, #826 und #839 ändern dieselbe Datei.
- **Suchbefehl als Beispiel („etwa“).** Die Bildschirme setzen Titel, Abschnittsköpfe und Zeilen über die benannten Parameter `title:`, `header:` und `label:` der Gainer-Komponenten; das Muster findet sie mit Zeilennummer. Freie `Text('…')`-Widgets deckt es nicht ab, deshalb kein Anspruch auf Vollständigkeit.
- **Keine zweite Stelle in `refinement/SKILL.md`.** Der Skill verweist für das Design auf den Readiness-Vertrag; eine Kopie müsste bei jeder Änderung mitgepflegt werden.
- **ADDED statt MODIFIED.** Die Pflicht ist neu. Nach `implement-issue` Schritt 2 bekommt sie eine eigene Anforderung, statt „Visueller Entwurf im hybrid-Refinement“ zu verlängern.
- **Eigene Testdatei.** Folge-PRs ändern dieselbe Datei. Wie bei #838, #840 und #849 hält ein eigener Test Konflikte klein. Der Test prüft das Suchmuster an Beispielzeilen statt an Produktdateien, damit Umbenennungen in der App ihn nicht brechen.

## Risks / Trade-offs

- [Das Muster findet nicht jede Beschriftung] → Der Satz nennt den Befehl als Beispiel; der Agent liest die Fundstellen im Code und ergänzt bei Bedarf.
- [Mehr Aufwand vor dem Rendern] → Ein `git grep` je Datei ersetzt eine Korrektur samt erneutem Rendern nach dem Fund.
