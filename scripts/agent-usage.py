"""Zeigt den Verbrauch von Claude-Code- und Codex-Sessions samt Subagents (nur lesend).

Aufruf (Claude-Pfad ohne .jsonl, Unterordner subagents/ liegt daneben):

    python3 -I scripts/agent-usage.py ~/.claude/projects/<slug-des-arbeitsverzeichnisses>/<session-id>

Eine einzelne Datei `<session-id>/subagents/agent-<id>.jsonl` wertet nur diesen Subagent aus;
so übergibt ein über das Agent-Tool delegierter Subagent seinen Verbrauch (retro Schritt 1).

Lief ein Thread in mehreren Providern, alle zugeordneten Transkripte übergeben, etwa zusätzlich
das Codex-Transkript `~/.codex/sessions/<jahr>/<monat>/<tag>/rollout-<...>.jsonl`; archivierte Transkripte
liegen direkt unter `~/.codex/archived_sessions/rollout-<...>.jsonl`. Das Format (Claude, Codex,
unbekannt) wird je Datei erkannt.

Der Slug ist der Pfad des Arbeitsverzeichnisses der Session mit '-' statt '/' und '.'
(bei T3-Worktrees also der Worktree-Pfad, nicht der Repo-Pfad); `ls ~/.claude/projects | grep Gainer`
zeigt alle.

Pro Transkript (Hauptsession und subagents/*.jsonl): Modell, Turns, Ø- und Max-Kontext,
Cache-Neuaufbauten über 100k Token, Tool-Ergebnisse über 20.000 Zeichen und Anteil am
Gesamtgewicht. Danach Gewicht pro Modell und pro Stunde (UTC).

Gewicht = Input + Cache-Writes + 0,1 * Cache-Reads + 5 * Output (Token). Das ist eine
grobe Näherung für die Last auf das Kontingent, keine Abrechnung. Steht eine Antwort in
mehreren Zeilen (Streaming), zählt die letzte Zeile mit den vollständigen Output-Tokens.
Große Tool-Ergebnisse zählen nur Textzeichen, keine Bilder.

Codex: bevorzugt `token_usage_record` (je `response_id` einmal, Feld `usage`), nur ohne
solche Datensätze `event_msg`/`token_count` mit `last_token_usage`; kumulative Summen
(`thread_token_usage`, `total_token_usage`) werden nie addiert. `input_tokens` enthält dort
Cache-Reads (`cached_input_tokens`) und Cache-Writes, Reasoning ist Teil von `output_tokens`.
Transkripte ohne erkanntes Format oder ohne Nutzungsdaten erscheinen als fehlende Abdeckung,
nicht als 0.

Beispiel (gekürzt):

    Gewicht gesamt 62.1M (Näherung, keine Abrechnung), 40 Transkripte, 40 mit Nutzungsdaten
    Gewicht  Anteil  Turns  Ø-Ktx  Max-Ktx  Neuaufb.  Große  Provider Modell   Transkript
      25.2M  40.6%    415   434k     717k        12      5  claude   opus     agent-a32a1bcb4007545a2
"""

import collections
import glob
import json
import os
import sys

REBUILD_TOKENS = 100_000
BIG_RESULT_CHARS = 20_000
JSONL_SUFFIX = ".jsonl"
CLAUDE_TYPES = {"user", "assistant", "system", "summary"}
CODEX_TYPES = {"session_meta", "turn_context", "response_item", "event_msg", "token_usage_record", "compacted"}
MISSING_REASONS = {"unknown": "unbekanntes Format", "missing": "Datei nicht gefunden"}
TEXT_PARTS = {"text", "input_text", "output_text"}
CODEX_TOOL_OUTPUTS = {"function_call_output", "custom_tool_call_output"}


def weight(usage):
    """Grobe Näherung der Kontingentlast, siehe Modul-Docstring."""
    return (
        (usage.get("input_tokens") or 0)
        + (usage.get("cache_creation_input_tokens") or 0)
        + 0.1 * (usage.get("cache_read_input_tokens") or 0)
        + 5 * (usage.get("output_tokens") or 0)
    )


def context_size(usage):
    return sum(
        usage.get(key) or 0 for key in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")
    )


def text_length(content):
    """Zeichen im Text eines Tool-Ergebnisses; Bilder und JSON-Escapes zählen nicht."""
    if isinstance(content, str):
        return len(content)
    if isinstance(content, list):
        return sum(
            len(part.get("text") or "") for part in content if isinstance(part, dict) and part.get("type") in TEXT_PARTS
        )
    return 0


def count_big_results(message):
    """Zählt Tool-Ergebnisse einer User-Nachricht, die BIG_RESULT_CHARS überschreiten."""
    content = message.get("content")
    if not isinstance(content, list):
        return 0
    return sum(
        1
        for part in content
        if isinstance(part, dict)
        and part.get("type") == "tool_result"
        and text_length(part.get("content")) > BIG_RESULT_CHARS
    )


def read_records(path):
    """Liefert alle JSON-Objekte einer JSONL-Datei; kaputte Zeilen werden übersprungen."""
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            try:
                record = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(record, dict):
                yield record


def detect_format(path):
    """'claude', 'codex' oder 'unknown' anhand der Datensatztypen."""
    for record in read_records(path):
        kind = record.get("type")
        if kind in CODEX_TYPES:
            return "codex"
        if kind in CLAUDE_TYPES or isinstance(record.get("message"), dict):
            return "claude"
    return "unknown"


def read_transcript(path):
    """Liest ein Claude-Transkript: letzte Zeile je Nachrichten-ID und Zahl großer Tool-Ergebnisse."""
    # Eine gestreamte Antwort steht in mehreren Zeilen mit derselben ID; erst die
    # letzte trägt die vollständigen output_tokens. Deshalb gewinnt die letzte Zeile.
    messages = {}
    big_results = 0
    for record in read_records(path):
        message = record.get("message") or {}
        if record.get("type") == "user":
            big_results += count_big_results(message)
        usage = message.get("usage")
        if not usage:
            continue
        message_id = message.get("id") or record.get("uuid")
        messages[message_id] = (usage, record.get("timestamp") or "", message.get("model") or "-")
    return messages, big_results


def codex_to_claude_usage(usage):
    """Bildet Codex-Nutzung auf die Claude-Schlüssel ab, ohne Cache doppelt zu zählen."""
    cached = usage.get("cached_input_tokens") or 0
    written = usage.get("cache_write_input_tokens") or 0
    return {
        "input_tokens": max((usage.get("input_tokens") or 0) - cached - written, 0),
        "cache_read_input_tokens": cached,
        "cache_creation_input_tokens": written,
        "output_tokens": usage.get("output_tokens") or 0,
    }


class CodexTranscript:
    """Sammelt je Antwort eine Codex-Nutzung, das aktuelle Modell und große Tool-Ergebnisse."""

    def __init__(self):
        self.records = {}
        self.counts = []
        self.big_results = 0
        self.model = "-"
        self.previous_total = None

    def add(self, record):
        payload = record.get("payload")
        handler = getattr(self, "on_" + str(record.get("type")), None)
        if isinstance(payload, dict) and handler:
            handler(payload, record.get("timestamp") or "")

    def on_turn_context(self, payload, _timestamp):
        self.model = payload.get("model") or self.model

    def on_response_item(self, payload, _timestamp):
        if payload.get("type") in CODEX_TOOL_OUTPUTS and text_length(payload.get("output")) > BIG_RESULT_CHARS:
            self.big_results += 1

    def on_token_usage_record(self, payload, timestamp):
        if isinstance(payload.get("usage"), dict):
            response_id = payload.get("response_id") or f"record-{len(self.records)}"
            self.records[response_id] = (codex_to_claude_usage(payload["usage"]), timestamp, self.model)

    def on_event_msg(self, payload, timestamp):
        if payload.get("type") != "token_count":
            return
        info = payload.get("info") or {}
        last, total = info.get("last_token_usage"), info.get("total_token_usage")
        # Dieselbe Meldung kann mehrfach kommen; dann bleibt die kumulative Summe gleich.
        if not isinstance(last, dict) or (total is not None and total == self.previous_total):
            return
        self.previous_total = total
        self.counts.append((codex_to_claude_usage(last), timestamp, self.model))

    def messages(self):
        # Nie beide Quellen zählen: sie beschreiben dieselben Antworten.
        return self.records or {f"count-{index}": entry for index, entry in enumerate(self.counts)}


def read_codex_transcript(path):
    """Liest ein Codex-Transkript: eine Nutzung je Antwort und Zahl großer Tool-Ergebnisse."""
    transcript = CodexTranscript()
    for record in read_records(path):
        transcript.add(record)
    return transcript.messages(), transcript.big_results


def analyse(path):
    """Liest ein Transkript und gibt Provider, Abdeckung, Kennzahlen und Gewicht pro Stunde zurück."""
    provider = detect_format(path)
    if provider == "codex":
        messages, big_results = read_codex_transcript(path)
    elif provider == "claude":
        messages, big_results = read_transcript(path)
    else:
        messages, big_results = {}, 0

    contexts = []
    per_hour: collections.Counter[str] = collections.Counter()
    models: collections.Counter[str] = collections.Counter()
    total_weight = 0.0
    rebuilds = 0
    for usage, timestamp, model in messages.values():
        contexts.append(context_size(usage))
        rebuild_tokens = usage.get("cache_creation_input_tokens") or 0
        if provider == "codex":
            # Codex meldet Cache-Writes meist nicht; ein Cache-Miss zeigt sich als großer ungecachter Input.
            rebuild_tokens = max(rebuild_tokens, usage.get("input_tokens") or 0)
        if rebuild_tokens > REBUILD_TOKENS:
            rebuilds += 1
        current = weight(usage)
        total_weight += current
        per_hour[timestamp[:13]] += current
        models[model] += current
    return {
        "provider": provider,
        "covered": bool(messages),
        "turns": len(contexts),
        "avg_context": sum(contexts) / len(contexts) if contexts else 0,
        "max_context": max(contexts, default=0),
        "rebuilds": rebuilds,
        "big_results": big_results,
        "weight": total_weight,
        "per_hour": per_hour,
        "model": models.most_common(1)[0][0] if models else "-",
        "models": models,
    }


def short_model(name):
    for family in ("opus", "sonnet", "haiku"):
        if family in name:
            return family
    return name[:12]


def transcript_paths(argument):
    """Ein Claude-Sessionpfad liefert Hauptdatei und subagents/*.jsonl, eine Datei nur sich selbst."""
    root = argument.rstrip("/").removesuffix(JSONL_SUFFIX)
    paths = [root + JSONL_SUFFIX] + sorted(glob.glob(os.path.join(root, "subagents", "*" + JSONL_SUFFIX)))
    return root, [path for path in paths if os.path.isfile(path)]


def transcript_name(root, path, single_root):
    name = os.path.basename(path).removesuffix(JSONL_SUFFIX)
    if path == root + JSONL_SUFFIX:
        return "main" if single_root else name
    return name


def collect_results(arguments):
    """Analysiert alle Eingaben; ein Pfad ohne Datei erscheint als fehlende Abdeckung."""
    results = []
    for argument in arguments:
        root, paths = transcript_paths(argument)
        if not paths:
            # Ein falscher Pfad darf bei mehreren Eingaben nicht wie volle Abdeckung aussehen.
            results.append((os.path.basename(root), {"provider": "missing", "covered": False}))
        for path in paths:
            results.append((transcript_name(root, path, len(arguments) == 1), analyse(path)))
    return results


def print_table(covered, total):
    print("Gewicht  Anteil  Turns  Ø-Ktx  Max-Ktx  Neuaufb.  Große  Provider Modell   Transkript")
    for name, result in sorted(covered, key=lambda item: -item[1]["weight"]):
        print(
            f"{result['weight'] / 1e6:6.1f}M {result['weight'] / total:6.1%} "
            f"{result['turns']:6d} {result['avg_context'] / 1e3:5.0f}k {result['max_context'] / 1e3:7.0f}k "
            f"{result['rebuilds']:9d} {result['big_results']:6d}  "
            f"{result['provider']:8} {short_model(result['model']):8} {name[:40]}"
        )


def print_shares(covered, total):
    per_hour: collections.Counter[str] = collections.Counter()
    per_model: collections.Counter[str] = collections.Counter()
    per_provider: collections.Counter[str] = collections.Counter()
    for _, result in covered:
        per_hour.update(result["per_hour"])
        per_model.update(result["models"])
        per_provider[result["provider"]] += result["weight"]

    print("\nProvideranteil:")
    for provider, value in per_provider.most_common():
        print(f"  {provider:8} {value / total:6.1%}")

    print("\nModellanteil:")
    for model, value in per_model.most_common():
        print(f"  {short_model(model):8} {value / total:6.1%}")

    print("\nGewicht pro Stunde (UTC):")
    for hour, value in sorted(per_hour.items()):
        print(f"  {hour or '?':13} {value / 1e6:6.2f}M {'#' * int(value / total * 100)}")


def main(argv=None):
    arguments = sys.argv[1:] if argv is None else argv
    if not arguments:
        sys.exit("Aufruf: python3 -I scripts/agent-usage.py <transkript-oder-session-ohne-.jsonl> [...]")
    results = collect_results(arguments)
    if all(result["provider"] == "missing" for _, result in results):
        sys.exit("Keine Transkripte gefunden.")

    covered = [(name, result) for name, result in results if result["covered"]]
    missing = [(name, result) for name, result in results if not result["covered"]]
    if not covered:
        print(f"Keine Nutzungsdaten in {len(results)} Transkripten; kein Verbrauch messbar.")
        print_missing(missing, len(results))
        return 1

    total = sum(result["weight"] for _, result in covered) or 1.0
    print(
        f"Gewicht gesamt {total / 1e6:.1f}M (Näherung, keine Abrechnung), "
        f"{len(results)} Transkripte, {len(covered)} mit Nutzungsdaten"
    )
    print_table(covered, total)
    print_missing(missing, len(results))
    print_shares(covered, total)
    return 0


def print_missing(missing, total_count):
    if not missing:
        return
    print(f"\nUnvollständige Abdeckung: {len(missing)} von {total_count} Transkripten ohne Nutzungsdaten")
    for name, result in missing:
        reason = MISSING_REASONS.get(result["provider"], f"{result['provider']} ohne Nutzungsdaten")
        print(f"  {name[:40]}: {reason}")


if __name__ == "__main__":
    sys.exit(main())
