---
name: create-idea
description: Erstelle eine frühe Produkt- oder Verbesserungsidee als GitHub-Issue mit Nutzen, Annahmen, offenen Fragen und ausdrücklicher Empfehlung zum anschließenden Refinement.
metadata:
  layer: "2"
  direct_skills: ["create-issue", "search-issue", "set-issue-status"]
  direct_scripts: []
---

# Create Idea

Vor dem Anlegen [search-issue](../search-issue/SKILL.md) mit mehreren Problem-/Ursachenvarianten und state=all verwenden. Vorhandene Idee oder bereits gelöste Ursache fachlich prüfen und Treffer/Entscheidung an create-issue übergeben. Bei gekürzter Suche eingrenzen und erneut suchen; Suchfehler sind kein Beleg fehlender Duplikate. Bestehende passende Issues erhalten statt eine zweite Idee zu erzeugen.

Nach Neuanlage über [set-issue-status](../set-issue-status/SKILL.md) Backlog gemäß [Issue-Lifecycle](../issue-lifecycle.md) verifizieren/setzen. Bei wiederverwendeten Issues keinen bestehenden Fortschritt zurückstufen.

Lies [die Architektur](../architecture.md) und den [fachlichen Abschlussvertrag](../domain-completion.md). Eingabe: eine kurze Idee, optional Repository. Übernimm einen geerbten Modus. Der Auftrag umfasst das Erstellen eines GitHub-Issues. Eine Idee ist ein früher Backlog-Eintrag; ihr Erfassen setzt kein vollständiges Refinement voraus. Es gibt keinen reinen Entwurfsmodus in diesem Skill.

1. Verstehe das beschriebene Problem und den gewünschten Nutzen. Erfasse vorhandene Informationen, ohne technische Lösungen oder Akzeptanzkriterien zu erfinden. Fehlende Angaben als offene Fragen markieren; nur nachfragen, wenn selbst der Sinn der Idee oder ihr Zielrepository unklar ist.
2. Schreibe einen kurzen deutschen Titel und einen Body mit Problem/Zielgruppe, gewünschtem Nutzen, Idee, bekannten Grenzen, Evidenz, Annahmen und offenen Fragen. Erste Akzeptanzkriterien dürfen als vorläufige Vorschläge enthalten sein. Unbelegte Aussagen als Hypothese kennzeichnen. Keine erfundene Priorität, Aufwandsschätzung oder Bereitschaft zur Implementierung.
3. Ergänze im Issue-Body einen Abschnitt „Nächster Schritt“: „Diese Idee benötigt vor der Umsetzung ein Refinement. Empfehlung: Den Skill refinement für dieses Issue ausführen und offene Fragen sowie Akzeptanzkriterien klären.“ Keine Umsetzungsbereitschaft behaupten.
4. Über [create-issue](../create-issue/SKILL.md) im gewünschten Repository speichern und die tatsächliche Issue-URL bestätigen. Bei fehlender Repository-Zuordnung in hybrid gezielt klären, in agentic `needs-input` zurückgeben. Der untere Skill prüft Duplikate; vorhandene Ideen nicht doppelt anlegen. Bei einem vorhandenen passenden Issue die Empfehlung nur ergänzen, wenn sie fehlt und eine Ergänzung vom Auftrag umfasst ist. Bei API-Fehlern kein erfolgreiches Anlegen behaupten.
5. Neu angelegte Ideen kennzeichnen: Titel beginnt mit „Idee: “, Label `enhancement`; wiederverwendete Issues behalten Titel und Labels. Ein Label `idea` gibt es nicht; keines anlegen und kein fehlendes Label melden. Keine `ready`- oder Delivery-Labels setzen.

Liefere Issue-URL, vorhandene Annahmen und offene Fragen sowie die konkrete Empfehlung `$refinement <issue-nummer>`. Refinement ist der notwendige nächste fachliche Schritt vor Umsetzung, wird durch create-idea aber nicht automatisch ausgeführt. Erzeugt weder einen OpenSpec-Change noch eine Implementierung. Melde den fachlichen Abschluss samt Umwegen an den Aufrufer für die anschließende Retro; dieser L2-Skill ruft die L3-Retro nicht selbst auf.
