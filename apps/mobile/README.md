# Gainer Mobile

This is the iOS Flutter app and Gainer's only client. Its calendar, check-in,
nutrition, training and "Mehr" tabs work offline-first on a local Drift database
and sync with the backend; native features (HealthKit, camera, Bluetooth heart
rate, Live Activities, speech recognition, passkeys) are bridged via Pigeon.
See the repository [README](../../README.md) for the feature overview.

## Pinned toolchain

`tool/toolchain.json` records the official Flutter stable release, Dart version,
archive SHA-256 values, iOS deployment target and pinned macOS/Xcode runner. The
Windows SDK is cached under the repository's ignored `artifacts/flutter-sdk`
directory and is deliberately separate from any preinstalled Flutter SDK.
CI runs on GitHub's `xcode-27` runner with pinned Xcode 27.1 (iOS 27 SDK, as App
Store Connect requires from April 2027), an Apple Silicon ARM64 image,
and downloads the official ARM64 archive for the same Flutter 3.47.7 revision
and Dart 3.13.5 used by the Windows SDK. It verifies the archive SHA-256 and
checks the runner architecture before use, avoiding Rosetta translation. The
macOS job runs doctor, simulator build and native tests (the screenshot capture
is paused in CI). They run on two runners: one builds app, extensions and the
XCTest bundle once with `build-for-testing` and uploads the products, the other
then downloads them, boots the simulator and runs XCTest on them with
`test-without-building`. A fresh simulator keeps a runner busy for minutes after
its first boot, so it does not share one with the build. Formatting,
Pigeon bindings, analysis and the Flutter tests run in parallel Linux jobs with
the pinned Linux archive; the tests are split across shards by
`tool/test_shard.py`, which fails unless every test file is in exactly one shard.
The signed build waits for these jobs and does not repeat them. The SonarQube
coverage run uses the same shards, and `tool/merge_lcov.py` merges their reports.
`pubspec.lock` locks all Dart packages.

On Windows, install or extract the pinned Flutter SDK to
`artifacts/flutter-sdk/3.47.7/flutter`, then run:

```powershell
pwsh ./scripts/Verify-Mobile.ps1
```

The script rejects a non-stable channel, another Flutter revision or another
Dart version before resolving packages. It runs Dart formatting, Pigeon code
generation, analysis, the cognitive complexity check and widget tests. Add `-BuildIosSimulator` on macOS with
the pinned Xcode installation to include an unsigned simulator build. Windows
cannot build iOS targets.

The cognitive complexity check reports every declaration in `lib` above 15,
the limit of Sonar rule S3776, before the PR gate does. Its tool package
`tools/dart-complexity` pins its own dependencies apart from this app. Set it up
once with `dart pub get --enforce-lockfile` in that directory. Then, with the
pinned SDK's `dart` on `PATH`, `python3 scripts/check_dart_cognitive_complexity.py`
checks the Dart files changed since `origin/main` (committed, staged, unstaged
and new), and `--all` checks all of `lib` like the FlutterChecks phase.
Generated code is skipped as in Sonar. The check has no recursion increment
and does not score standalone field lambdas, so Sonar stays the binding gate.

`dart tools/dart-complexity/lints.dart apps/mobile` checks the conventions
`flutter analyze` does not know: layer imports, Cupertino only, clipboard and
haptics through their components, synced tables written only by the sync code,
Sonar S3358 and S107 (with a baseline in `parameter_baseline.dart` that may only
shrink) and files no entry point reaches. It parses without resolving, needs no
`flutter pub get` and runs in the FlutterChecks phase. After `flutter pub get`,
`dart tools/dart-complexity/unused.dart apps/mobile` lists public declarations
that nothing or only tests use; it is a report, not a CI gate.

`ci.yml` calls `mobile.yml` for pull requests and `main`. Format, analysis and
the Flutter tests with goldens and coverage run for every app change; the iOS
build and XCTest run only when native code, Pigeon definitions, plugins or the
toolchain change (`scripts/ci_changes.py`), and always for releases.

Mobile CI caches the official macOS Flutter SDK archive and only the public
`pub.dev` package and hash directories. Cache keys include the runner OS and
architecture plus the pinned toolchain; the Dart package key also includes the
mobile manifest and lockfile. The SDK archive SHA-256 is checked whether it
comes from cache or a fresh download, and `pub get --enforce-lockfile` plus all
analysis, tests and builds still run. Cache restore/save is time-limited and
non-blocking, so a miss or cache-service failure falls back to a normal clean
download and dependency restore. This iOS project has no tracked CocoaPods or
Swift Package lockfile, so CI does not cache Pods, derived data or build
outputs. The simulator job populates these caches; the signed job restores them
before loading signing materials and does not save cache entries. No runtime
speedup has been measured yet. Signed manual runs use a separate concurrency
group from automatic verification runs, so a cache or verification update does
not cancel an in-progress signed build.

The simulator workflow creates a fresh, uniquely named iPhone simulator on
GitHub Actions instead of reusing a pre-existing runner device. It writes the
run token and ownership record before boot, prepares the selected runtime's
dyld shared cache, then uses `simctl bootstatus` to start and wait for that
device. The hosted runner is discarded after the job, simulator included, so
no cleanup step runs. The 45-minute run `38460768539`
passed Flutter tests and the iOS app build, then stopped after simulator
selection before XCTest began. This narrows the stall to simulator startup,
though it does not establish the simulator service's internal cause. Apple's
[Xcode 26.1.1 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26_1-release-notes)
document a possible first-boot failure after a macOS upgrade and recommend
generating the dyld shared cache before boot. For a single selected runtime,
the CI mitigation uses the targeted update form also used by
[Chromium's iOS simulator setup](https://chromium.googlesource.com/chromium/src/+/93b31d4424cb0fddb7cb5a901f21eb9859270658/ios/build/bots/scripts/iossim_util.py).
That run used the then-pinned Xcode 26.3 on `macos-15`; applicability is not
confirmed. The change retains the full XCTest suite and uploads its result
bundle when one is produced.

The iOS simulator gate captures the five fixture-backed tabs and exercise trend
chart in light and dark appearance. It also captures check-in and nutrition editors in
both appearances, plus the goal editor, date picker, workout screen, and
minimized workout bar in light appearance, at `artifacts/mobile/ui-captures/`.
These PNGs use the simulator's native system font and are the visual-review
artifacts; widget-test renderer previews are not used as evidence of native
typography or appearance.

For a readable local preview on Windows, set `GAINER_REVIEW_FONT` to a local
Segoe UI or Arial `.ttf` file and run `flutter test --no-pub
test/ui/core/ui_design_preview_test.dart` from `apps/mobile`. It writes a
separate set of `*-windows-font-substitution.png` files under
`artifacts/mobile/local-ui-preview/`. This substitutes a local typeface in the
widget-test renderer; only the iOS simulator captures above represent native
iOS typography and appearance.

Drift schemas use the pinned code generator. Regenerate their Dart bindings with
`dart run build_runner build --delete-conflicting-outputs` from `apps/mobile`.

The manual `Mobile CI` dispatch can produce a signed IPA for review, or upload
it to App Store Connect for TestFlight processing when `upload_testflight` is
explicitly enabled. That option implies a signed build, stays behind the
`ios-beta` environment approval and successful simulator gate, and does not
submit the app for public App Review or invite testers. The `ios-beta` GitHub
Environment holds four non-secret identifier variables: `APPLE_TEAM_ID`, `IOS_BUNDLE_ID`,
`IOS_WIDGET_BUNDLE_ID`, and `IOS_APP_GROUP_ID`. It also requires exactly five
signing secrets: `IOS_DISTRIBUTION_CERTIFICATE_P12_BASE64`,
`IOS_DISTRIBUTION_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`,
`IOS_WIDGET_PROVISIONING_PROFILE_BASE64`, and
`IOS_WATCH_PROVISIONING_PROFILE_BASE64` (App Store profile of the embedded
Apple Watch app `<IOS_BUNDLE_ID>.watchkitapp` with HealthKit). TestFlight additionally needs
the three Environment secrets `APP_STORE_CONNECT_KEY_ID`,
`APP_STORE_CONNECT_ISSUER_ID`, and `APP_STORE_CONNECT_PRIVATE_KEY`; these are
read only when an upload is explicitly requested. See the [Apple Developer setup
guide](docs/apple-developer-setup.md) for profile and variable setup. The
non-secret GitHub variable
`GAINER_API_ORIGIN` may override the documented deployment origin
`https://gainer.markfort.xyz`; it must be an HTTPS origin without
credentials, paths, queries or fragments. The workflow passes it as a Dart
define, and missing or mismatched signing data
fails before archiving. Runner and widget share the marketing version (the
`marketing_version` input, else the highest `v*` release tag, else
`pubspec.yaml`) and a default build number from the workflow run and attempt.
Regular releases upload through the `Release` workflow instead (see
`deploy/RUNBOOK.md`, section "Release").
The `ios-beta` environment currently requires manual review by `PlaySkyHD` and
is limited to `main`. Dispatching either signed mode from another branch fails
right away in the `dispatch-guard` job; use `--ref main`. Signed-IPA-only mode creates an Actions artifact that is
not a private distribution channel: repository readers may be able to download
the signed IPA. Never put secrets, provisioning profiles or certificates in
the artifact, and do not request an IPA-artifact build until its audience and
distribution method are intended. TestFlight mode does not attach the IPA;
Apple processing and manual tester assignment still follow the upload.

The app handles its private `gainer://` routes and one universal link:
invitation links `https://gainer.markfort.xyz/accept-invitation#token=…`
(entitlement `applinks:gainer.markfort.xyz`, `applinks` in the edge's
`apple-app-site-association`). Flutter's built-in deep linking
(`FlutterDeepLinkingEnabled`) delivers them; `GainerMobileApp` answers them
before the navigator sees them, so no navigation error logs the token. Only a
signed build on a physical iPhone can prove the link opens the app; deploy the
edge before distributing such a build, because Apple caches the association
file.

## Golden tests

Golden tests (`matchesGoldenFile`, tagged `golden` in `dart_test.yaml`) compare
widget renders against PNGs in `test/**/goldens/` that match x86-64 Linux
(`ubuntu-latest`, as in CI). macOS and ARM Linux rasterize slightly differently,
so run tests there with `flutter test --exclude-tags golden`. CI checks the
goldens in the Flutter tests of `mobile.yml` (`ubuntu-latest`), and locally on
x86-64 Linux with `flutter test --tags golden`.
Regenerate references only on x86-64 Linux with
`flutter test --update-goldens --tags golden`.
Before pushing or starting `goldens.yml`, run each new or changed golden test
file once locally with `flutter test --tags golden <file>` from `apps/mobile` and
read the whole output. Fix runtime, finder, layout and other assertion errors.
On macOS and ARM Linux only the expected image comparison differences (for a new
reference, the missing PNG) may fail in this smoke run; they do not replace the
later comparison on x86-64 Linux, and the references are not written there.
Without x86-64 Linux, push the branch and run
`gh workflow run goldens.yml --ref <branch>`. After the run, download its artifact
with `gh run download <run-id> -n goldens -D <empty-directory>` (gh does not
overwrite existing files), copy the contents onto `apps/mobile/` and commit only
the expected PNGs.
If the diff changes files under `apps/mobile/lib/ui/`, check all existing goldens
before opening the PR, not only those in affected folders (PR #808, PR #906): on
x86-64 Linux run `flutter test --tags golden` from `apps/mobile`; otherwise push
the branch and run `goldens.yml` before creating the PR (`ci.yml` only runs once
the PR exists). Check every PNG in the artifact: take over expected changes, fix
unexpected ones as a regression in the code and do not commit them. No artifact
("Keine neuen oder geänderten Goldens") means the existing goldens are unchanged.

## Architecture boundary

The Cupertino shell is driven by `MobileShellViewModel` and provided with
Provider. Network, persistence and Apple system services belong in injected
services/repositories. Typed platform ports live under
`lib/data/services/platform`; Pigeon schema changes belong in
`pigeons/mobile_platform_api.dart` and generated bindings must be regenerated
with the pinned Pigeon version. The secure-session port has an iOS Keychain
adapter; other native ports and feature journeys remain in progress.

The iOS bridge stores only opaque, API-origin-bound session checkpoints in the
Keychain with `WhenUnlockedThisDeviceOnly` accessibility and iCloud
synchronization disabled. A new app installation clears retained checkpoints.
The checkpoint holds the device session's rotating refresh token; it is
rewritten after every refresh. Passwords and access tokens are never stored.
