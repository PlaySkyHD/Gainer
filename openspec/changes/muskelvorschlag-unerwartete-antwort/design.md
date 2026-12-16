# Design

## Context

`OpenAiMuscleSuggester.ParseResponse` liest die Anbieterantwort mit `GetProperty` und `EnumerateArray` ohne Typprüfung. `SuggestAsync` übersetzt nur `OpenAiProviderException` und `JsonException` in `MuscleSuggestionException`; alle anderen Ausnahmen werden zum 500. Die Ernährungs-Adapter nutzen für denselben Schritt `OpenAiOutputText.Read`, der bei jeder unerwarteten Form `JsonException` wirft.

## Goals / Non-Goals

**Goals:** Ein Leser für den Ausgabetext aller OpenAI-Adapter; jede unerwartete Antwortform wird zu `JsonException` und damit zu 502.

**Non-Goals:** Änderungen an der Auswertung von `ProviderReply` oder am Fehler-Mapping in `SuggestAsync`.

## Decisions

- **Gemeinsamer Leser statt eigener Typprüfungen:** `OpenAiOutputText.Read` deckt alle Formen schon ab und ist getestet. Eine zweite Implementierung würde auseinanderlaufen.
- **Verschieben nach `Gainer.Infrastructure.Ai`:** Der Leser wird von Training und Ernährung genutzt und gehört nicht in den Ernährungs-Namespace. Er bleibt `internal`, Inhalt unverändert.
- **Verworfen: `catch (Exception)` in `SuggestAsync`:** Würde echte Programmfehler als Anbieterfehler tarnen.

## Risks / Trade-offs

- [Gültige Antworten verhalten sich anders] → Beide Leser nehmen den ersten nicht leeren `output_text` der `message`-Einträge; einziger Unterschied: Einträge mit `type`/`text` ohne String-Wert werden übersprungen statt eine Ausnahme zu werfen. Bestehende Tests der drei Adapter sichern das ab.
