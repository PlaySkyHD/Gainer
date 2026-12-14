---
description: 'Regeln für den Sync zwischen App und Backend.'
applyTo: 'apps/mobile/lib/data/repositories/sync/**,apps/mobile/lib/data/models/api/sync_api_models.dart,apps/mobile/lib/ui/features/sync/**,src/Gainer.Core/Sync/**,src/Gainer.Contracts/Sync/**,src/Gainer.Infrastructure/Persistence/Sync*.cs,src/Gainer.Infrastructure/Persistence/*MutationHandler.cs,src/Gainer.Api/Controllers/Sync*.cs'
paths:
  - "apps/mobile/lib/data/repositories/sync/**"
  - "apps/mobile/lib/data/models/api/sync_api_models.dart"
  - "apps/mobile/lib/ui/features/sync/**"
  - "src/Gainer.Core/Sync/**"
  - "src/Gainer.Contracts/Sync/**"
  - "src/Gainer.Infrastructure/Persistence/Sync*.cs"
  - "src/Gainer.Infrastructure/Persistence/*MutationHandler.cs"
  - "src/Gainer.Api/Controllers/Sync*.cs"
---

# Sync

- Ein wartender Stand je Ressource. Neue Änderungen fassen den noch nicht gesendeten Outbox-Eintrag zusammen; Zwischenschritte einzeln nachzuspielen erzeugt Konflikte, sobald ein früher Schritt hängt. Das gilt nur für Typen in `forceableAggregateTypes` (`local_conflict_recovery.dart`). Ein neuer Typ, dessen Mutationsbody der Arbeitskopie entspricht, kommt in diese Menge; das schaltet auch das Erzwingen bei Konflikten frei. Jeder Typ außerhalb (etwa Body nur mit geänderten Feldern wie `user-profile`) wartet je Änderung einzeln; diese Ausnahme im selben Change in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, ergänzen.
- Abhängigkeiten zuerst senden (Übung vor Training). Eine fehlende Referenz ist kein Konflikt, sondern ein Grund zu warten.
- Ist das Gerät nicht Schreibgerät, sieht der Nutzer das sofort und kann übernehmen. Sonst sammeln sich unbemerkt Änderungen.
- Datenbankfehler nicht als Versionskonflikt melden. Ein Unique-Fehler als `stale_base_version` erscheint in der App als „neuere Version auf dem Server“, auch mit nur einem Gerät, und die Selbstheilung greift nicht. Unerklärliche Konflikte zuerst als Integrationstest gegen Postgres nachstellen.
- Neue Sync-Ressource ⇒ Protokollversion erhöhen. Alte Apps brechen den Pull bei unbekanntem Typ ab und rücken den Cursor nicht vor. Den Typ in `SyncResourceProtocol` mit Mindestprotokoll eintragen und `SyncProtocol.CurrentVersion` sowie `nativeSyncProtocolVersion` erhöhen.
- Schreibt der MCP-Server einen neuen Ressourcentyp, braucht `three_way_merge.dart` Regeln dafür (Protokoll siehe `backend.instructions.md`, „MCP-Connector“). Ausnahme: Ein Typ darf ohne Regeln bleiben, wenn eine fremde Änderung bewusst als sichtbarer Konflikt endet; Typ und Grund stehen dann im Doc-Kommentar von `supportsThreeWayMerge` und in der Spec `offline-sync`, Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“. Erzwingbar muss der Typ dafür nicht sein. Heute gilt das für `body-goal` und `cardio-session` (#833).
