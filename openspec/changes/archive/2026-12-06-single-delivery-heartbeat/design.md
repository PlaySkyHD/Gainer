# Design

## Kontext

Siehe [Vorschlag](proposal.md) und den veröffentlichten Auftrag [#703](https://github.com/PlaySkyHD/Gainer/issues/703). Der bestehende Abschnitt in `batch-delivery.md` besitzt bereits Intervall, Stillstandsgrenze und Watch-Abgrenzung; erweitert wird sein Geltungsbereich. Der restliche Batch-Vertrag bleibt auf Batches begrenzt.

## Ziele und Nichtziele

Ein zentraler Verfahrensvertrag soll Batch- und Einzelverantwortung eindeutig zuordnen. Die Umsetzung bleibt Markdown; es entsteht kein Scheduler-Adapter und keine neue Datenverarbeitung in UI, Persistenz, Sync, API, Analytics, RAG oder AI.

## Entscheidungen

- `batch-delivery.md#heartbeat-und-stillstand` bleibt die Quelle; `deliver-issue` erhält direkt nach dem Modusabsatz nur Trigger und Verweis. Eine Kopie des Verfahrens würde auseinanderlaufen.
- Der Einzel-Laufdatensatz wird über das absolute Git-Common-Dir gefunden. Scheduler-ID, Eigentümer und ein gegebenenfalls erteilter Folgeauftrag gehören in diesen bestehenden lokalen Datensatz, nicht in Produktdateien. Ein Batch-Kind bleibt unter seinem Orchestrator.
- Die Laufzeit belegt Aktivität und vorhandene Sessions. Vor einem Folgeschritt wird der stabile Übergabeschlüssel mit `starting` gespeichert; danach werden `started` und Session-ID gesichert. Da etwa T3-Launch keinen Retry-Schlüssel besitzt, gibt es keine behauptete Exactly-once-Garantie: unklare Antworten werden abgeglichen oder blockiert, niemals blind wiederholt.
- Der bestehende Requirement-Name und die drei Szenarionamen bleiben erhalten. Die präzisierte Löschbedingung wartet bei ausdrücklich beauftragtem Folgeschritt auf bestätigte Übergabe. Weitere Randfälle stehen als Szenarien im selben MODIFIED-Block.
- Die neue Session übernimmt ausschließlich den erteilten Auftrag. Release-Vorbereitung verleiht keine Zustimmung zu Draft oder Dispatch; der Release-Skill bleibt maßgeblich.

## Risiken und Abwägungen

- Unklare Launch-Antwort → dauerhaften Übergabestatus und Laufzeit prüfen, bei fehlendem Beleg blockieren.
- Doppelte Überwachung → Eigentümer und Scheduler-ID speichern, Batch-Kinder ausnehmen.
- Vorzeitiges Löschen → Endbericht und offenen Folgeschritt gemeinsam bewerten; endgültiger Abbruch räumt trotzdem auf.

## Einführung und Prüfung

Keine Laufzeitmigration. Die Dokumentation wird mit dem PR wirksam und kann als Dokumentationsänderung zurückgenommen werden. Szenarien werden gegen den Text durchgegangen; bestehende Skill-Tests, Layer-Check und gepinnte OpenSpec-Validierung prüfen die Struktur. Es werden keine produktiven Scheduler-, Session- oder Release-Aktionen allein zum Test ausgeführt.
