# Design

## Context

Die Widget-Extension liest bisher keine gemeinsamen Daten. `NativeExtensionSnapshotStore` schreibt einen neutralen Snapshot mit Generation in die App Group; `clear` hinterlässt bei Sitzungsende eine Sperrgeneration. Plan, Ziele und Mahlzeiten liegen lokal in den Repositories. Anzeige, Texte und Randfälle sind in #1150 bestätigt.

## Goals / Non-Goals

**Goals:** Werte wie in der Übersicht, keine Werte des Vortags, keine Werte eines anderen oder abgemeldeten Kontos.

**Non-Goals:** neue Server-Endpunkte, Sync, Migration, Änderungen aus dem Widget.

## Decisions

- **Eigener Vertrag `GainerTodaySnapshot`** unter `gainer.extension.today.v1`, getrennt vom neutralen Snapshot. Verworfen: Erweiterung des neutralen Snapshots (vermischt neutrale und persönliche Daten) und Netzabfrage im Widget (bräuchte ein Sitzungstoken in der Extension).
- **Eigene Datei `Shared/GainerTodaySnapshot.swift`** statt `GainerWidgetContracts.swift`: Sie importiert nur Foundation. `scripts/check_shared_swift.sh` testet damit Decodierung, Tagesauswahl und Texte unter Linux.
- **Ganze Zahlen im Vertrag.** Die App rundet Ziel und Gegessenes einzeln wie die Ernährungskarte; das Widget bildet nur die Differenz. So gibt es keine zweite Rundung in Swift.
- **`proteinComplete`** ergänzt den Vertrag aus #1150: Kennt ein Eintrag sein Protein nicht, nennt die Übersicht keinen Rest. Das Widget zeigt dann gegessen und Ziel statt „offen“. Ohne jeden Proteinwert steht „Protein nicht erfasst“.
- **Gleiche Rechnung wie die Übersicht:** `dayTarget` mit Tagesart und Aktivitätsausgleich über 29 Vortage. Ein Test vergleicht den Stand mit `CalendarViewModel`.
- **Plan-Text:** Zuerst ein laufendes Training, dann der erste offene Plan, dann „… · erledigt“ mit dem zuletzt beendeten Training, sonst Ruhetag, Pausiert, „Als Nächstes“ oder „Kein Plan“. Folgetage kennen weder „läuft“ noch „erledigt“.
- **Ein Publisher je Konto.** Änderungen starten höchstens einen Timer von 1,5 Sekunden, damit der Stand nach zwei Sekunden geschrieben ist. Weitere Änderungen starten ihn nicht neu; sonst käme der Stand bei ständiger Eingabe nie an. Alle Läufe gehen durch eine Warteschlange. Geschrieben wird nur geänderter Inhalt, dazu nach einem Zonenwechsel derselbe Inhalt, damit das Widget neu lädt.
- **Generation wie bisher** aus der Installationsdatenbank. Der Coordinator beendet den Publisher vor `clear`; `clear` schreibt die Sperrgeneration vor dem Löschen.
- **Start ohne Konto löscht ebenfalls.** Endet die Sitzung, während die App nicht läuft (gesperrt, widerrufen, Absturz beim Abmelden), gibt es keinen Konto-Scope, der aufräumt. Bisher lagen dort nur neutrale Daten. Ein eben über Widget oder Kurzbefehl vorgemerkter Einstieg bleibt dabei erhalten und öffnet sich nach der Anmeldung.
- **Schalter** in den Metadaten des `LocalSyncStore`, je Konto und Gerät. Scheitert das Schreiben in die App Group, stellt die App die alte Wahl wieder her und meldet den Fehler. Ist schon die gespeicherte Wahl nicht lesbar, zeigt der Schalter die zuletzt bestätigte, und der nächste Lauf liest sie neu.
- **Timeline:** ein Eintrag jetzt und je einer zu jeder folgenden lokalen Mitternacht. Zur nächsten Mitternacht fragt iOS neu an; so gilt nach einem Zeitzonenwechsel wieder der lokale Tag, und die übrigen Einträge sichern ab, falls iOS später lädt.
- **Runder Sperrbildschirm:** Der Bogen trägt unten „kcal“, über dem Ziel „über“, damit die Zahl eindeutig bleibt. Ausgeblendet passt nur „Gainer öffnen“ hinein; VoiceOver nennt beides (Nutzerentscheidung vom 22.12.2026).
- **Von iOS ausgeblendet:** Ist die Ansicht wegen `privacySensitive` geschwärzt, nennt auch das VoiceOver-Label keine Werte.

## Risks / Trade-offs

- [Sync nach „Lokalen Stand erzwingen“] → Er läuft an der Kontositzung vorbei; das Widget wird erst beim Schließen von „Sync & Gerät“ oder bei der Rückkehr in die App aktuell. Vom Nutzer am 23.12.2026 akzeptiert, Folge-Issue #1166.
- [Zeitzonenwechsel ohne geöffnete App] → Bis zum nächsten Laden gelten die vorberechneten Mitternachten; beim Öffnen der App schreibt der Publisher neu, sobald sich eine der nächsten sieben Mitternachten verschoben hat, auch bei gleichem Tag und Inhalt. Der UTC-Versatz allein genügt nicht: Santiago und Buenos Aires haben am 4. April 2026 tagsüber denselben, aber verschiedene nächste Mitternachten.
- [Liest die App die Trainings nicht, etwa bei einem Datenbankfehler] → Sie schreibt keinen falschen Stand, der alte bleibt bis zum nächsten Auslöser.

## Migration Plan

Keine. Ältere App-Versionen kennen das Widget nicht; unbekannte Schemaversionen zeigen „Gainer öffnen“.
