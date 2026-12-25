#!/usr/bin/env bash
# Typprüft und testet den geteilten Foundation-only-Swift-Code unter Linux.
#
# Die Dateien in SOURCES (aus apps/mobile/ios/Shared) und TESTS (aus
# apps/mobile/ios/RunnerTests) werden als SwiftPM-Paket mit Target "Runner" und
# Test-Target "RunnerTests" in Docker ($SWIFT_IMAGE) gebaut, dann läuft swift test.
# Vor Docker prüft das Skript die Imports: gelistete Quellen dürfen nur Foundation,
# gelistete Tests nur XCTest und Runner importieren, und jede Datei dieser Art in
# den beiden Ordnern muss gelistet sein.
#
# Nicht abgedeckt: Tests gegen Runner-Typen außerhalb von ios/Shared, etwa
# PlatformWatchState aus MobilePlatformApi.g.swift (Linux: #error("Unsupported
# platform.")), sowie Code mit UIKit, HealthKit, ActivityKit oder WatchKit.
# Dafür bleibt die CI ("iOS Simulator XCTest").
#
# Aufruf: scripts/check_shared_swift.sh
# Exit: 0 grün, 1 Kompilier- oder Testfehler, 2 Werkzeugfehler oder Listenabweichung.
set -euo pipefail

readonly SWIFT_IMAGE="swift:6.1"
readonly SHARED_DIR="apps/mobile/ios/Shared"
readonly TESTS_DIR="apps/mobile/ios/RunnerTests"
readonly -a SOURCES=(
  "$SHARED_DIR/GainerWatchContracts.swift"
  "$SHARED_DIR/GainerWatchScreen.swift"
  "$SHARED_DIR/GainerWatchSetDraft.swift"
  "$SHARED_DIR/GainerLiveSetEntry.swift"
  "$SHARED_DIR/GainerLiveSetCommandCenter.swift"
  "$SHARED_DIR/GainerTodaySnapshot.swift"
  "$SHARED_DIR/GpsTrackFilter.swift"
  "$SHARED_DIR/GainerWatchRecording.swift"
  "$SHARED_DIR/WatchRecordingStore.swift"
)
readonly -a TESTS=(
  "$TESTS_DIR/WatchScreenTests.swift"
  "$TESTS_DIR/WatchSetDraftTests.swift"
  "$TESTS_DIR/LiveSetTests.swift"
  "$TESTS_DIR/WatchRecordingTests.swift"
  "$TESTS_DIR/TodaySnapshotTests.swift"
)
readonly SOURCE_MODULES="Foundation"
readonly TEST_MODULES="XCTest Runner"
readonly LOG_TAIL=40

repo_root="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly repo_root

die() {
  local message="$1"
  echo "check_shared_swift: $message" >&2
  exit 2
}

# Gibt die importierten Module einer Datei aus, eines pro Zeile.
# Vor "import" dürfen Attribute (@testable, @preconcurrency, @_spi(X)) und
# Zugriffsmodifizierer (internal, public …) stehen.
# "import struct Foundation.Date" ergibt Foundation.
imported_modules() {
  local file="$1"
  local prefix='^[[:space:]]*((@[A-Za-z_]+(\([^)]*\))?|open|public|package|internal|fileprivate|private)[[:space:]]+)*'
  sed -nE "s/${prefix}import[[:space:]]+//p" "$file" |
    sed -E 's#//.*$##; s/\..*$//; s/[[:space:]]+$//; s/.*[[:space:]]//'
}

# Liefert die Module einer Datei, die nicht in der erlaubten Liste stehen.
foreign_modules() {
  local file="$1" allowed="$2" module
  while IFS= read -r module; do
    [[ -n "$module" ]] || continue
    if [[ " $allowed " != *" $module "* ]]; then
      echo "$module"
    fi
  done < <(imported_modules "$file")
}

is_listed() {
  local candidate="$1"
  shift
  local entry
  for entry in "$@"; do
    [[ "$entry" == "$candidate" ]] && return 0
  done
  return 1
}

list_problems=0

list_problem() {
  local message="$1"
  echo "check_shared_swift: $message" >&2
  list_problems=$((list_problems + 1))
}

# Gelistete Dateien: vorhanden und nur erlaubte Imports.
check_listed() {
  local list_name="$1" allowed="$2"
  shift 2
  local file module
  for file in "$@"; do
    if [[ ! -f "$repo_root/$file" ]]; then
      list_problem "$file fehlt (steht in $list_name)"
      continue
    fi
    while IFS= read -r module; do
      list_problem "$file importiert $module; in $list_name ist nur $allowed erlaubt"
    done < <(foreign_modules "$repo_root/$file" "$allowed")
  done
}

# Nicht gelistete Dateien eines Ordners, die nur erlaubte Module importieren.
check_unlisted() {
  local dir="$1" list_name="$2" allowed="$3"
  shift 3
  local path file
  for path in "$repo_root/$dir"/*.swift; do
    [[ -f "$path" ]] || continue
    file="$dir/${path##*/}"
    is_listed "$file" "$@" && continue
    if [[ -z "$(foreign_modules "$path" "$allowed")" ]]; then
      list_problem "$file importiert nur $allowed: in $list_name aufnehmen"
    fi
  done
}

check_lists() {
  check_listed SOURCES "$SOURCE_MODULES" "${SOURCES[@]}"
  check_listed TESTS "$TEST_MODULES" "${TESTS[@]}"
  check_unlisted "$SHARED_DIR" SOURCES "$SOURCE_MODULES" "${SOURCES[@]}"
  check_unlisted "$TESTS_DIR" TESTS "$TEST_MODULES" "${TESTS[@]}"
  [[ $list_problems -eq 0 ]] || die "Listen in scripts/check_shared_swift.sh weichen ab, Befunde: $list_problems"
}

ensure_docker() {
  command -v docker >/dev/null 2>&1 || die "docker fehlt im PATH"
  docker info >/dev/null 2>&1 || die "Docker-Daemon nicht erreichbar (docker info schlägt fehl)"
}

write_package() {
  local package_dir="$1"
  mkdir -p "$package_dir/Sources/Runner" "$package_dir/Tests/RunnerTests"
  cat >"$package_dir/Package.swift" <<'SWIFT'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GainerSharedSwift",
    targets: [
        .target(name: "Runner", path: "Sources/Runner"),
        .testTarget(name: "RunnerTests", dependencies: ["Runner"], path: "Tests/RunnerTests"),
    ]
)
SWIFT
  local file
  for file in "${SOURCES[@]}"; do
    cp "$repo_root/$file" "$package_dir/Sources/Runner/"
  done
  for file in "${TESTS[@]}"; do
    cp "$repo_root/$file" "$package_dir/Tests/RunnerTests/"
  done
}

# Ersetzt Containerpfade durch Repo-Pfade, damit Fehler auf die Quelle zeigen.
to_repo_paths() {
  sed -e "s#/w/Sources/Runner/#$SHARED_DIR/#g" -e "s#/w/Tests/RunnerTests/#$TESTS_DIR/#g"
}

main() {
  [[ $# -eq 0 ]] || die "keine Argumente erwartet"
  check_lists
  ensure_docker

  work="$(mktemp -d "${TMPDIR:-/tmp}/gainer-swift.XXXXXX")"
  trap 'rm -rf "$work"' EXIT
  write_package "$work/pkg"
  local log="$work/swift-test.log"

  echo "swift test in $SWIFT_IMAGE (${#SOURCES[@]} Quellen, ${#TESTS[@]} Testdateien) …"
  local status=0
  docker run --rm --network none -v "$work/pkg:/pkg:ro" "$SWIFT_IMAGE" \
    bash -c 'cp -r /pkg /w && cd /w && swift test' >"$log" 2>&1 || status=$?

  case "$status" in
    0)
      grep -A1 "Test Suite 'All tests'" "$log" | grep -E 'Executed [0-9]+ tests?' || true
      echo "check_shared_swift: grün"
      ;;
    125 | 126 | 127)
      echo "check_shared_swift: Docker-Fehler (Exit $status), letzte $LOG_TAIL Zeilen:" >&2
      tail -n "$LOG_TAIL" "$log" | to_repo_paths >&2
      exit 2
      ;;
    *)
      if [[ $status -ge 128 ]]; then
        echo "check_shared_swift: Container abgebrochen (Exit $status), letzte $LOG_TAIL Zeilen:" >&2
        tail -n "$LOG_TAIL" "$log" | to_repo_paths >&2
        exit 2
      fi
      echo "check_shared_swift: swift test fehlgeschlagen (Exit $status)"
      echo "----- Fehler -----"
      grep -E "error:|Test Case '.*' failed" "$log" | to_repo_paths | awk '!seen[$0]++' || true
      echo "----- letzte $LOG_TAIL Zeilen -----"
      tail -n "$LOG_TAIL" "$log" | to_repo_paths
      exit 1
      ;;
  esac
}

main "$@"
