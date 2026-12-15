#!/usr/bin/env bash
# Prüft das TLA+-Modell des Offline-Syncs (formal/sync) mit TLC.
#
# Drei Gruppen von Läufen:
#   1. Prüfläufe: jede Konfiguration in formal/sync muss ohne Verletzung und
#      ohne Deadlock durchlaufen.
#   2. Bekannte Befunde: die strenge Fassung einer Eigenschaft muss verletzt
#      sein, solange der Code den Befund hat (README, "Befunde").
#   3. Gegenproben: ein abgeschalteter Schutz muss genau die erwartete
#      Eigenschaft verletzen. Sonst prüft das Modell diesen Schutz nicht mehr.
#
# Aufruf: scripts/check_tla.sh [--verify-only]
#   --verify-only  nur Gruppe 1
# Umgebung: TLC_WORKERS (Standard 4), TLC_HEAP (Standard 2g),
#           TLC_KEEP=1 behält Konfigurationen und TLC-Ausgaben zur Analyse.
# Exit: 0 alles wie erwartet, 1 Abweichung, 2 Werkzeugfehler.
set -euo pipefail

readonly TLA_VERSION="1.7.4"
readonly TLA_URL="https://github.com/tlaplus/tlaplus/releases/download/v${TLA_VERSION}/tla2tools.jar"
readonly TLA_SHA256="936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88"
readonly WORKERS="${TLC_WORKERS:-4}"
readonly HEAP="${TLC_HEAP:-2g}"
# Fester Fingerprint statt des zufälligen Standards: gleiche Läufe, gleiche Zahlen.
readonly FP_INDEX=0

# Prüfläufe: Konfigurationen in formal/sync
readonly -a VERIFY=(Sync SyncHandover SyncNet SyncDelta SyncRefs)

# Erwartete Verletzungen: Name|Konfiguration|Änderungen (Name=Wert;…)|Eigenschaft
readonly -a EXPECT=(
  "befund-eigener-tombstone|SyncNet||NoSpuriousConflictStrict"
  "befund-eigener-batch|SyncDelta||ConvergedWhenCaughtUpStrict"
  "ohne-basispruefung|Sync|CheckBase=FALSE|NoLostUpdate"
  "ohne-schreibgeraet|Sync|CheckWriter=FALSE|OnlyWriterAccepted"
  "ohne-quittung|SyncNet|ReplayById=FALSE|NoSpuriousConflict"
  "ohne-eigen-pruefung|Sync|OwnOnlyRebase=FALSE|NoLostUpdate"
  "zusammenfassen-gesendet|SyncNet|CoalesceUnsentOnly=FALSE|NoSpuriousConflict"
  "delta-zusammenfassen|SyncDelta|SeparateDeltaEntries=FALSE|NoSilentLoss"
  "verweis-ohne-warten|SyncRefs|AwaitReferences=FALSE|NoDependencyConflict"
  "basis-nicht-heben|SyncDelta|AdvanceBase=FALSE|NoSpuriousConflict"
  "uebergabe-ohne-sperre|SyncHandover|FreezeDuringHandover=FALSE|FeedFrozenDuringHandover"
)

repo_root="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly model_dir="$repo_root/formal/sync"
readonly cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/gainer-tla"
readonly jar="$cache_dir/tla2tools-${TLA_VERSION}.jar"

die() {
  echo "check_tla: $*" >&2
  exit 2
}

sha256_of() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | cut -d' ' -f1
  else
    shasum -a 256 "$file" | cut -d' ' -f1
  fi
}

ensure_java() {
  command -v java >/dev/null 2>&1 || die "java fehlt (Java 17, z. B. actions/setup-java)"
  local spec
  spec="$(java -XshowSettings:properties -version 2>&1 |
    awk -F' = ' '/java.specification.version/ { print $2 }')"
  case "$spec" in
    1.* | "") die "Java 11 oder neuer nötig, gefunden: ${spec:-unbekannt}" ;;
    *) ;;
  esac
}

ensure_jar() {
  if [[ -f "$jar" && "$(sha256_of "$jar")" == "$TLA_SHA256" ]]; then
    return
  fi
  mkdir -p "$cache_dir"
  local tmp
  tmp="$(mktemp "$cache_dir/download.XXXXXX")"
  echo "Lade tla2tools.jar ${TLA_VERSION} …"
  if ! curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 20 --max-time 300 -o "$tmp" "$TLA_URL"; then
    rm -f "$tmp"
    die "Download fehlgeschlagen: $TLA_URL"
  fi
  local actual
  actual="$(sha256_of "$tmp")"
  if [[ "$actual" != "$TLA_SHA256" ]]; then
    rm -f "$tmp"
    die "SHA-256 von tla2tools.jar stimmt nicht: $actual"
  fi
  mv "$tmp" "$jar"
}

# Schreibt eine Konfiguration mit geänderten Konstanten und nur einer Eigenschaft.
derive_cfg() {
  local base="$1" overrides="$2" invariant="$3" out="$4"
  awk -v ov="$overrides" -v inv="$invariant" '
    BEGIN {
      n = split(ov, pairs, ";")
      for (i = 1; i <= n; i++) {
        split(pairs[i], kv, "=")
        val[kv[1]] = kv[2]
        seen[kv[1]] = 0
      }
    }
    /^INVARIANTS/ { print "INVARIANTS"; print "    " inv; skip = 1; next }
    skip { next }
    /^    [A-Za-z]+ = / && ($1 in val) { print "    " $1 " = " val[$1]; seen[$1] = 1; next }
    { print }
    END {
      for (k in seen) if (!seen[k]) { print "unbekannte Konstante " k > "/dev/stderr"; exit 1 }
    }
  ' "$base" >"$out"
}

# Führt TLC in einem eigenen Verzeichnis aus; Ausgabe in $dir/tlc.log.
run_tlc() {
  local dir="$1" cfg="$2"
  shift 2
  cp "$model_dir/Sync.tla" "$dir/Sync.tla"
  (
    cd "$dir"
    java -XX:+UseParallelGC "-Xmx$HEAP" -cp "$jar" tlc2.TLC \
      -workers "$WORKERS" -fp "$FP_INDEX" -metadir "$dir/states" \
      "$@" -config "$cfg" Sync.tla >"$dir/tlc.log" 2>&1
  )
}

failures=0

report_failure() {
  local label="$1" log="$2" reason="$3"
  failures=$((failures + 1))
  echo "FEHLER $label: $reason"
  grep -E '^Error:' "$log" | head -n 5 || true
  echo "----- letzte Zeilen der TLC-Ausgabe -----"
  tail -n 80 "$log"
  echo "-----------------------------------------"
}

states_of() {
  local log="$1"
  grep -oE '[0-9]+ distinct states found' "$log" | tail -n 1 | cut -d' ' -f1
}

verify() {
  local name="$1"
  local dir="$work/verify-$name"
  mkdir -p "$dir"
  cp "$model_dir/$name.cfg" "$dir/$name.cfg"
  local start=$SECONDS status=0
  run_tlc "$dir" "$name.cfg" || status=$?
  local took=$((SECONDS - start))
  if [[ $status -eq 0 ]] && grep -q 'Model checking completed. No error has been found.' "$dir/tlc.log"; then
    printf 'ok      %-28s %9s Zustände %4d s\n' "$name.cfg" "$(states_of "$dir/tlc.log")" "$took"
  else
    report_failure "$name.cfg" "$dir/tlc.log" "Verletzung, Deadlock oder Fehler (TLC-Exit $status)"
  fi
}

expect_violation() {
  local entry="$1" name base overrides invariant
  IFS='|' read -r name base overrides invariant <<<"$entry"
  local dir="$work/expect-$name"
  mkdir -p "$dir"
  if ! derive_cfg "$model_dir/$base.cfg" "$overrides" "$invariant" "$dir/$name.cfg"; then
    die "Konfiguration für $name nicht ableitbar"
  fi
  local start=$SECONDS status=0
  # -deadlock: hier zählt nur die erwartete Eigenschaft.
  run_tlc "$dir" "$name.cfg" -deadlock || status=$?
  local took=$((SECONDS - start))
  if grep -qF "Error: Invariant $invariant is violated." "$dir/tlc.log"; then
    printf 'ok      %-28s verletzt %-28s %4d s\n' "$name" "$invariant" "$took"
  else
    report_failure "$name" "$dir/tlc.log" \
      "erwartete Verletzung von $invariant blieb aus ($base.cfg, ${overrides:-ohne Änderung}, TLC-Exit $status)"
  fi
}

main() {
  local option="${1:-}" verify_only=0
  case "$option" in
    "") ;;
    --verify-only) verify_only=1 ;;
    *) die "unbekannte Option: $option" ;;
  esac

  ensure_java
  ensure_jar

  work="$(mktemp -d "${TMPDIR:-/tmp}/gainer-tla.XXXXXX")"
  if [[ "${TLC_KEEP:-0}" == 1 ]]; then
    echo "Ausgaben bleiben in $work"
  else
    trap 'rm -rf "$work"' EXIT
  fi

  local total_start=$SECONDS
  echo "Prüfläufe (keine Verletzung, kein Deadlock):"
  local name
  for name in "${VERIFY[@]}"; do
    verify "$name"
  done

  if [[ $verify_only -eq 0 ]]; then
    echo "Erwartete Verletzungen (bekannte Befunde und Gegenproben):"
    local entry
    for entry in "${EXPECT[@]}"; do
      expect_violation "$entry"
    done
  fi

  echo "Gesamt: $((SECONDS - total_start)) s, Abweichungen: $failures"
  [[ $failures -eq 0 ]] || exit 1
}

main "$@"
