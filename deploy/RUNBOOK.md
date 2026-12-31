# Gainer VPS runbook

This runbook deploys the private, invitation-only MVP at `https://gainer.markfort.xyz` to one Linux VPS. Aspire is the application/publish model; Docker Compose supervises production. The existing host Caddy service remains the only public TLS endpoint.

## Network topology

```text
Internet :80/:443
       -> host Caddy (TLS and certificates)
       -> 127.0.0.1:8081
       -> Gainer edge container :80 (API reverse proxy only)
       -> API and PostgreSQL on the private Compose network
```

Do not publish container port 443 and do not add a UFW rule for 8081. The existing `game.markfort.xyz` Caddy site remains unchanged.

## Host preparation

1. Verify that the `A`/`AAAA` record for `gainer.markfort.xyz` resolves to the VPS.
2. Use an unprivileged deployment user with key-based SSH. Disable SSH password authentication and root login after initial setup; restrict port 22 to trusted administration addresses where practical.
3. Keep Docker Engine, the Compose plugin, Caddy, and OS security updates installed. UFW permits public TCP 80/443 and the restricted SSH rule only.
4. Set up the S3 backup bucket as described in [Backup storage (Backblaze B2)](#backup-storage-backblaze-b2).
5. Create `/etc/gainer/secrets` owned by root with mode `0700`. Keep the secret files root-owned with mode `0444`: the root-only parent directory prevents host users from traversing to them, while Docker's non-root application UID can read the individual bind-mounted secret. Never put their values in the repository, image, Compose output, logs, or shell history.
6. Copy `deploy/.env.example` to `/etc/gainer/deployment.env`, make it root-readable, and set `RESTIC_REPOSITORY` and the immutable image tags. Keep `GAINER_SITE_ADDRESS=:80` and `GAINER_EDGE_PORT=8081`.
7. Set `OPENFOODFACTS_CONTACT_EMAIL` to a monitored technical address. Keep the default HTTPS base URL unless a deliberate compatible mirror is used. The shipped limits (12 barcode and 8 search requests/minute), 8-second timeout and 1 MB response cap stay below the provider budgets; reduce them if the provider requests it.

The account operator file has this shape and is consumed only by the explicit one-time provision command:

```json
{"email":"operator@example.invalid","password":"replace-with-a-long-unique-password"}
```

## Existing host Caddy

Add this separate site block to `/etc/caddy/Caddyfile`; do not replace or edit the other application's block:

```caddyfile
gainer.markfort.xyz {
    encode zstd gzip
    reverse_proxy 127.0.0.1:8081
}
```

Do not configure `trusted_proxies` on host Caddy. It must replace any client-supplied `X-Forwarded-For` with the real client address; the Gainer edge trusts host Caddy and passes that address on, and the API uses it for per-client rate limits on sign-in, token refresh and `/health/ready`.

Back up the current file, validate the candidate, and reload only a valid configuration:

```sh
cp --preserve=all /etc/caddy/Caddyfile /etc/caddy/Caddyfile.before-gainer
caddy validate --config /etc/caddy/Caddyfile
systemctl reload caddy
```

If validation fails, restore the backup and do not reload. Host Caddy automatically obtains and renews the certificate. Its state belongs to the host service and is intentionally not mounted into or backed up by the Gainer stack.

## Publish and deploy

```sh
aspire publish --project src/Gainer.AppHost/Gainer.AppHost.csproj --output-path artifacts/aspire --non-interactive
docker compose --env-file /etc/gainer/deployment.env -f deploy/compose.yaml config --quiet
docker compose --env-file /etc/gainer/deployment.env -f deploy/compose.yaml pull
docker compose --env-file /etc/gainer/deployment.env -f deploy/compose.yaml up -d --wait
```

The one-shot migrator must finish successfully before the API starts. Never bypass it: the API stays unready until the schema problem is understood.

### GitHub Actions deployment

The manually dispatched `Deploy production` workflow builds immutable API, migrator, edge and backup images in GHCR and rolls the selected commit out through `/srv/gainer/releases/<commit>`. Configure these repository or `production` environment secrets before its first run:

- `VPS_HOST`: the VPS hostname or address.
- `VPS_USER`: an unprivileged deployment user with permission to run the scoped Docker deployment commands.
- `VPS_SSH_KEY`: a dedicated Ed25519 private key used only by this workflow.
- `VPS_KNOWN_HOSTS`: the verified OpenSSH host-key line for the VPS; never obtain it with `StrictHostKeyChecking=no` inside the workflow.

Install the matching public key on the VPS only after verifying its fingerprint. Prefer a dedicated deployment account and a narrowly scoped sudoers rule over unrestricted root SSH. The workflow uses GitHub's short-lived token to authenticate the server to GHCR during the rollout; no long-lived registry password is required. Production values such as `OPENFOODFACTS_CONTACT_EMAIL` remain in `/etc/gainer/deployment.env` and are never copied into GitHub Actions.

Before reloading host Caddy, smoke-test the loopback edge while preserving the public Host header:

```sh
curl --fail --silent -H 'Host: gainer.markfort.xyz' http://127.0.0.1:8081/health/live
curl --fail --silent -H 'Host: gainer.markfort.xyz' http://127.0.0.1:8081/health/ready
```

After the Caddy reload, test the public path:

```sh
curl --fail --silent https://gainer.markfort.xyz/health/live
curl --fail --silent https://gainer.markfort.xyz/health/ready
curl --head --silent http://gainer.markfort.xyz
ss -lntup
```

HTTP must redirect to HTTPS, the certificate must match `gainer.markfort.xyz`, and 8081 must appear only on `127.0.0.1`. Confirm from another host that 8081, PostgreSQL, OTLP, and Aspire are not reachable.

After the first successful external TLS test, enable this response header in the `gainer.markfort.xyz` host-Caddy block, validate and reload Caddy, and repeat the tests:

```caddyfile
Strict-Transport-Security "max-age=31536000; includeSubDomains"
```

Do not use `preload` until every subdomain is permanently HTTPS-only.

Provision the initial operator once with the API image's `--provision-account-operator` command and the same database and secret mounts. Delete or rotate the provisioning file after success. The account gets two Identity roles: `AccountOwner` (the operator of server and infrastructure; only this command grants it) and `AccountOperator` (admin of the account management). Invite colleagues in the app; an admin can make other active accounts admins there. Neither role grants access to fitness data. The migration `AddAccountOwnerRole` gives every account that was `AccountOperator` before it also `AccountOwner`, so an existing operator keeps the server command below.

### Release

A release is a named version `vX.Y.Z` of one commit on `main`: the backend is deployed and the app is uploaded to TestFlight from exactly that commit. Start it with the agent skill `release`, not by hand:

1. The skill collects the OpenSpec changes archived since the last `v*` tag and the merged PRs without a change, proposes the version and writes German release notes. The first line of the notes is the marker `<!-- gainer-release-notes: vX.Y.Z sha=<sha> -->`.
2. You approve version, commit and notes. Only then the skill creates (or updates) the draft release `vX.Y.Z` and dispatches `Release` with `version` and `sha` from `main`.
3. `Release` runs `validate` → `backend` (the `Deploy production` workflow) → `ios` (the `Mobile CI` gates and the signed TestFlight upload with `CFBundleShortVersionString = X.Y.Z`) → `publish`.

`validate` fails, and nothing is deployed, uploaded or tagged, when the run is not dispatched from `main`, the SHA is not a full SHA reachable from `main`, the version is malformed, already tagged or not greater than the highest `v*` tag (`0.1.0` before the first release), or when there is not exactly one draft release for the version whose notes start with the matching marker and contain more than the marker. API errors count as failures.

`publish` creates the tag and publishes the draft only after deploy and upload succeeded. If anything fails earlier, the release stays a draft without a tag: fix the cause and dispatch `Release` again with the same version and SHA. This only helps when the cause lies in the workflow, the release scripts or the configuration on `main`: `backend` and `ios` build the given SHA, so a fix in the released code needs a new commit, and the `release` skill then starts again with that SHA, new approval and the updated draft. Deploying the same SHA again is safe, and the TestFlight build number grows with the run number and attempt. For a transient runner or infrastructure failure without a code fix (for example a simulator boot timeout), re-run the failed jobs instead (`gh run rerun <run-id> --failed`): successful jobs such as the backend deploy keep their result, and the failed jobs and the jobs that depend on them, such as `ios`, `testflight-notes` and `publish`, run again. If only `publish` failed, re-run that job: it keeps a tag that already points at the SHA. A new dispatch is rejected once the tag exists; then publish the draft by hand (`gh release edit vX.Y.Z --draft=false`).

If `publish` fails with `GITHUB_TOKEN may not create the tag`, the release commit differs from `main` under `.github/workflows/` (for example an older SHA was released, or a workflow PR was merged during the run). GitHub then refuses the tag to `GITHUB_TOKEN`, which cannot get the workflows permission; `validate` already warns about this. Read the tag first (`gh api repos/PlaySkyHD/Gainer/git/matching-refs/tags/vX.Y.Z`). If `refs/tags/vX.Y.Z` points to another SHA, stop and change nothing; if it already points to the approved SHA, go straight to the re-run. If it is missing, `gh auth status` must list the `workflow` scope (otherwise `gh auth refresh -s workflow`). Then create it for the approved version and SHA only, `gh api -X POST repos/PlaySkyHD/Gainer/git/refs -f ref=refs/tags/vX.Y.Z -f sha=<sha>`, and read it back. Once the run has completed, re-run only `publish` (`gh run rerun <run-id> --job <job-id>`): it keeps the tag and publishes the draft. Other failed jobs such as `testflight-notes` are handled separately as described above. The skill `release` does this itself.

Release notes in the app and in TestFlight: `validate` takes only the sections `## Neu und verbessert`, `## Fehlerbehebungen` and `## KI-Assistenten` (in this order) of the draft (without the marker, `## Intern`, HTML comments and inline markup, `scripts/release_app_notes.py`). `ios` bundles them as `apps/mobile/assets/release_notes/release_notes.json`; `signed-ipa` stops before the build if they are not valid JSON or name another version. After an update the app shows them once as the sheet "Neu in Gainer X.Y.Z"; after a fresh install with a new sign-in it only stores the version. Builds without a release (manual `Mobile CI` dispatches, pull requests) bundle the checked-in `{}` and show nothing. The job `testflight-notes` (environment `ios-beta`) then waits until App Store Connect has processed the build (`VALID`, at most 45 minutes) and sets the same text, at most 4000 characters cut at whole items, as "What to Test" of the app's primary locale (`scripts/testflight_whats_new.py`). It is skipped when all three sections are empty. `publish` does not wait for it: if it fails, the run is red but the release is published. Then enter the text by hand in App Store Connect under TestFlight → the build → Test Details, or re-run the failed job once the build is processed. `## KI-Assistenten` asks users to update or reconnect the Gainer connector in their AI assistant; the skill `release` adds it only when MCP tools, their parameters or response fields, the MCP skills or `GainerMcpGuidance` changed since the last tag.

External testers: after `testflight-notes` the job `testflight-external` (environment `ios-beta`) waits for the same processed build, adds it to the external group named by `TESTFLIGHT_EXTERNAL_GROUP` and submits it for beta review (`scripts/testflight_refresh.py assign`); What to Test stays as `testflight-notes` set it. It also runs when `testflight-notes` was skipped or failed, as long as the upload succeeded. An existing submission for the build counts as success; without the variable the job ends green with a notice. `publish` does not wait for it either: if it fails (for example an internal or unknown group), the run is red but the release is published. Then add the build by hand in App Store Connect under TestFlight → the external group → Builds, or re-run the failed job.

The backend part shares the concurrency group `production-deployment` with manual `Deploy production` runs, which keeps at most one waiting run: a manual deploy dispatched while a release waits cancels the release's backend part, and the release stays a draft. Do not start a manual TestFlight upload with the `marketing_version` of an upcoming release: its build number (`run_number.run_attempt` of `Mobile CI`) is usually higher than the release run's, and App Store Connect then rejects the release upload because build numbers must grow within a version.

Rollback stays a manual `Deploy production` dispatch with an older commit (see "Monitoring, incidents, and rollback"); it creates no tag or release. A manually dispatched `Deploy production` run writes a release comparison into its job summary: whether the deployed commit matches the latest published release, or which release it deviates from (`scripts/deploy_release_hint.py`). A deviation or a failed comparison only adds a warning and never fails the deploy; runs called by `Release` skip this step. The manual `Deploy production` and `Mobile CI` dispatches keep working. A manual TestFlight upload takes the `marketing_version` input, else the highest `v*` tag, else the `pubspec.yaml` version. With `upload_testflight` it also adds its build to the external group and submits it for beta review in the job `testflight-external`, like a release; the input `distribute_external` (checked by default) turns that off for a single run. `Release` and `TestFlight refresh` call `Mobile CI` without this input and assign the group in their own jobs.

### Externes TestFlight / Beta App Review

Externe Tester bekommen einen Build erst nach Apples Beta App Review. Weil Gainer nur per Einladung erreichbar ist, braucht die Prüfung ein Login (Guideline 2.1(a)). Nur der erste Build einer Version braucht die volle Prüfung; jeder Build ist höchstens 90 Tage testbar (siehe „Automatic TestFlight refresh“). Zugangsdaten, Mail-Adressen und Namen gehören nie ins Repository, auch nicht in diesen Abschnitt.

#### 1. Prüfkonto anlegen

- Eine eigene, nur dafür genutzte Mail-Adresse des Betreibers wählen, zum Beispiel einen Alias.
- In der App unter Mehr → Kontoverwaltung einladen und den Link `/accept-invitation#token=…` auf einem eigenen Gerät annehmen. Ein starkes Passwort setzen und es nur im Passwortmanager und in App Store Connect hinterlegen.
- Danach zeigt die App „Einwilligung Gesundheitsdaten“: „Einwilligen“ wählen, damit Apple die App nutzen kann. Ohne diese Einwilligung antworten alle Fachendpunkte mit `403 health_consent_required`. Die KI-Zustimmung bleibt dagegen aus (siehe unten).
- Im Prüfkonto weder „Einwilligung widerrufen …“ noch „Konto löschen …“ ausprobieren: Beides sperrt das Konto sofort.
- Das Konto nicht zum Admin machen und nie deaktivieren, solange Prüfungen laufen: Apple verlangt ein Demo-Konto, das nicht abläuft.

#### 2. Nur Demodaten

- Ein paar ausgedachte Trainings, Mahlzeiten und Check-ins anlegen, keine echten Werte.
- Kein Strava verbinden, keine MCP-Verbindung einrichten, Apple Health auf dem Prüfgerät nicht freigeben.
- Die KI-Zustimmung im Prüfkonto nicht vorab erteilen, damit Apple den Dialog „KI-Auswertung erlauben?“ sieht. Wurde sie schon erteilt, unter Mehr → Datenschutz den Schalter „Fotos und Texte an OpenAI senden“ ausschalten.

#### 3. App Store Connect → TestFlight → Test Information

| Feld | Inhalt | Quelle |
| --- | --- | --- |
| Beta App Description | Text „Beta App Description“ unten (Pflichtfeld) | dieser Abschnitt |
| Feedback Email | Adresse, an die Tester aus TestFlight schreiben | Betreiber |
| Privacy Policy URL | `https://<GAINER_SITE>/datenschutz`; `<GAINER_SITE>` durch die tatsächliche Domain der Produktion ersetzen | Datenschutzseite (`deploy/Caddyfile`) |
| Marketing URL | optional, leer lassen | – |
| Contact Information | Vorname, Nachname, Telefon und Mail für Rückfragen der Prüfer | Betreiber |
| Sign-in required | ja, Benutzername (Mail-Adresse) und Passwort des Prüfkontos | Passwortmanager |
| Review Notes | Text „Review Notes (EN)“ unten, höchstens 4000 Byte | dieser Abschnitt |

#### 4. Vor der ersten Einreichung prüfen

- Die Variablen `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL`, `GAINER_PRIVACY_HOSTING` und `GAINER_PRIVACY_TRANSFERS` der Datenschutzseite sind gesetzt (Vorlage in `deploy/.env.example`). Die erste Zeile gibt `200` aus, die zweite `0`. Steht dort nicht `200`, wurde die Seite nicht geladen, und die `0` belegt nichts:

  ```sh
  curl -s -o /dev/null -w '%{http_code}\n' https://<GAINER_SITE>/datenschutz
  curl -s https://<GAINER_SITE>/datenschutz | grep -c 'nicht konfiguriert'
  ```

- Die Seite im Browser lesen: Unter „Verantwortlicher und Kontakt“ stehen Name samt vollständiger Postanschrift und eine erreichbare Kontakt-Mail. Ein leerer oder halber Wert fällt dem `grep` nicht auf.
- Checkliste für `GAINER_PRIVACY_TRANSFERS`, je Anbieter (Hosting, Backblaze B2, OpenAI, Open Food Facts, Strava) aus den eigenen Verträgen und Kontoeinstellungen geprüft:
  - Vertragsgesellschaft, also die Firma, mit der der Vertrag besteht.
  - Region bzw. Länder der Verarbeitung, zum Beispiel die tatsächliche Region des B2-Buckets.
  - Grundlage der Übermittlung: Angemessenheitsbeschluss, konkrete Garantie oder „kein Drittlandtransfer“, und wo Tester eine Kopie der Garantien bekommen.
  - Host-Webserver: ob und wie lange er Zugriffe mit IP-Adressen protokolliert.
- Die Datenschutzseite sagt: „Die Gainer-Dienste schreiben kein Zugriffsprotokoll mit IP-Adressen“ und nennt die Betriebsprotokolle der API (Abschnitt „Log dashboard (Loki and Grafana)“). Für den vorgelagerten Host-Caddy gilt, was in `GAINER_PRIVACY_TRANSFERS` steht: Schreibt er Zugriffslogs mit IP-Adressen (`log`-Direktive im Gainer-Block), nennt die Variable das samt Aufbewahrungsdauer. Bei einem Widerspruch zuerst die Variable anpassen. Schreibt der Host-Caddy ein Zugriffsprotokoll, braucht er für geteilte Seiten ebenfalls `log_skip /s/*` im Gainer-Block: Ihr Pfad enthält den Schlüssel des Links. Der Edge-Caddy setzt `log_skip` für `/s/*` bereits.
- Der eingereichte Build enthält die KI-Zustimmung. Ältere App-Versionen erhalten auf allen drei KI-Endpunkten 403 (`ai_consent_required`), bis in einer neuen Version zugestimmt wird.
- Der eingereichte Build enthält die Einwilligung in Gesundheitsdaten (#644). Nach dem Deploy erhalten ältere App-Versionen auf allen Fachendpunkten und über MCP `403 health_consent_required` und synchronisieren nicht mehr, bis die Person eine neue Version installiert und dort einwilligt. Lokale Einträge und ausstehende Änderungen bleiben dabei erhalten. Backend und App deshalb aus demselben Release ausliefern und Tester vorab auf das Update hinweisen.

#### 5. Externe Gruppe und Tester verwalten

- **Gruppe anlegen:** TestFlight → External Testing → Gruppe anlegen und den Build hinzufügen. Die Beta App Review startet mit dem ersten Build. Den Gruppennamen in der Variable `TESTFLIGHT_EXTERNAL_GROUP` (Environment `ios-beta`) nutzen „Release“, der manuelle Upload über `Mobile CI` und „Automatic TestFlight refresh“: Sie weisen jeden neuen Build dieser Gruppe zu und reichen ihn zur Beta App Review ein. Ein Handschritt ist nur nötig, wenn der Job `testflight-external` fehlschlägt.
- **Tester einladen:** per E-Mail oder öffentlichem Link (Limit 1–10 000). Für 5–8 Personen ist E-Mail die Empfehlung, weil Link-Tester anonym erscheinen und der Link weitergegeben werden kann.
- **Tester entfernen oder löschen:** in der Gruppe entfernen oder ganz löschen. Sie behalten den vorhandenen Build bis zu dessen Ablauf.
- **Gruppe beenden:** Gruppe löschen oder den öffentlichen Link deaktivieren; vorhandene Builds laufen wie oben aus.
- **App-Konten:** Die Gainer-Konten der Tester entstehen unabhängig davon per Einladung in der Kontoverwaltung (siehe „Invitation links (universal links)“). Eine TestFlight-Einladung allein gibt kein Konto.

#### 6. Löschanfragen

Löschanfragen von Testern kommen in der App (Mehr → Datenschutz → Konto löschen oder Widerruf der Einwilligung) oder per Mail an den Betreiber und laufen über den Ablauf unter [Löschanfragen](#löschanfragen).

#### 7. Texte zum Kopieren

Apple-Prüfer lesen die englischen Review Notes. Die deutschen Fassungen dienen der Abstimmung und den deutschsprachigen Feldern.

Beta App Description (DE):

```text
Gainer ist ein privater Fitness-Tracker für Familie und Freunde: Krafttraining, Cardio, Ernährung und tägliche Check-ins an einem Ort. Probier vor allem das Erfassen von Trainings und Mahlzeiten aus und schreib uns über TestFlight, was hakt oder fehlt.
```

Beta App Description (EN):

```text
Gainer is a private fitness tracker for family and friends: strength training, cardio, nutrition and daily check-ins in one place. Please focus on logging workouts and meals and tell us via TestFlight what feels broken or missing.
```

Review Notes (EN):

```text
Gainer is a private app for a small group of family members and friends, distributed only via TestFlight. There is no public sign-up; accounts are created by invitation. Please sign in with the demo account provided above; it contains demo data only. The UI is in German. AI features (meal estimate from text or photo, nutrition label scan, muscle suggestion for custom exercises, import of training plans from screenshots) send the photo or text to OpenAI only after the user agrees in a one-time consent dialog ("KI-Auswertung erlauben?"); consent can be revoked under 'Mehr → Datenschutz' (More → Privacy). Account deletion can be requested in the app under 'Mehr → Datenschutz → Konto löschen' (More → Privacy → Delete account); the account is locked at once and the operator then deletes all of its data from the Gainer database (Guideline 5.1.1(v)). Apple Health access is optional and is only requested after a user action: when the user starts an import or turns on the automatic weight import under 'Mehr → Apple Health' (More → Apple Health), saves a workout there by hand, or finishes a strength workout or cardio session, which the app then saves to Apple Health automatically (this can be turned off under 'Mehr → Apple Health'). Each permission dialog appears once; the app works fully without it.
```

Review Notes (DE):

```text
Gainer ist eine private App für einen kleinen Kreis aus Familie und Freunden und wird nur über TestFlight verteilt. Es gibt keine öffentliche Registrierung; Konten entstehen per Einladung. Bitte melde dich mit dem oben hinterlegten Demo-Konto an, es enthält nur Demodaten. Die Oberfläche ist deutsch. KI-Funktionen (Mahlzeit-Schätzung aus Text oder Foto, Etiketten-Scan, Muskelvorschlag für eigene Übungen, Übernahme von Trainingsplänen aus Screenshots) senden Foto oder Text erst nach einer einmaligen Zustimmung („KI-Auswertung erlauben?“) an OpenAI; die Zustimmung lässt sich unter ‚Mehr → Datenschutz‘ widerrufen. Die Löschung des Kontos lässt sich in der App unter ‚Mehr → Datenschutz → Konto löschen‘ anstoßen; das Konto wird sofort gesperrt, und der Betreiber löscht danach alle Daten aus der Gainer-Datenbank (Guideline 5.1.1(v)). Apple Health ist optional und wird nur nach einer Nutzeraktion angefragt: beim Start eines Imports oder beim Einschalten der automatischen Gewichtsübernahme unter ‚Mehr → Apple Health‘, beim Sichern eines Trainings von Hand oder nach dem Beenden eines Krafttrainings oder einer Cardio-Einheit, die die App dann automatisch in Apple Health sichert (abschaltbar unter ‚Mehr → Apple Health‘). Jeder Berechtigungsdialog erscheint einmal; die App funktioniert ohne.
```

### Automatic TestFlight refresh

TestFlight builds can be tested for at most 90 days. The workflow `TestFlight refresh` (`.github/workflows/testflight-refresh.yml`) runs every Monday at 05:23 UTC (cron `23 5 * * 1`). Its job `decide` reads App Store Connect only (`scripts/testflight_refresh.py decide`): a new build is due when the newest build of the app was uploaded at least 60 days ago (`uploadedDate`; the threshold is a constant in the script), or when the app has no build. A refresh therefore follows the last upload after 60 to about 67 days, more than 20 days before the build expires. Every release or manual upload resets the clock and adds its build to the external group itself (`testflight-external` in `Release` and `Mobile CI`, see "Release"), so the age of the newest build of the app is also the age of the newest build external testers have. When due, `upload` calls `Mobile CI` with `upload_testflight` from the current `main` commit, and `distribute` waits for `VALID`, sets the fixed What to Test text "Automatischer Testbuild vom aktuellen Entwicklungsstand, damit TestFlight nicht abläuft.", adds the build to the external beta group and submits it for beta review. An existing submission for the build counts as success.

- **Version and build number:** the target version is the highest `v*` tag (else `pubspec.yaml`), as for a manual upload. The build number is one more than the largest first component of all build numbers of that version in App Store Connect (`3.1` and `812.1` give `813`, none gives `1`); above `9999` the run fails before the build. Each refresh raises the build number of the released version, so a later manual upload of the same version needs a larger `build_number` input than the newest refresh build (see the warning about build numbers in "Release").
- **External group:** the variable `TESTFLIGHT_EXTERNAL_GROUP` in the environment `ios-beta` names the group in App Store Connect. Without it, the run uploads and sets What to Test, but assigns and submits nothing and says so in the job summary. An internal group or a name that matches no group fails the run in `decide`, before any build. Submitting needs the beta app description and review information in App Store Connect.
- **Dry run:** Actions → TestFlight refresh → Run workflow from `main`; `dry_run` is checked by default (`gh workflow run testflight-refresh.yml --ref main -f dry_run=true`). It only reads and writes the newest build's age, target version, next build number and group into the job summary; no build, upload or submission starts. With `dry_run=false` the run uploads and distributes at once, without the age check.
- **Turning it off:** Actions → TestFlight refresh → "…" → Disable workflow; "Enable workflow" turns it on again.
- **Inactivity:** GitHub disables scheduled workflows in a public repository after 60 days without repository activity. Then the run stops silently and builds expire. Check the workflow page after quiet periods and turn it on again with "Enable workflow" (or `gh workflow enable testflight-refresh.yml`); a dry run afterwards shows whether a refresh is due.

### Invitation links (universal links)

Invitation links have the form `https://gainer.markfort.xyz/accept-invitation#token=…`. The token sits in the fragment, which browsers never send, so it reaches neither host Caddy nor the edge. With the app installed, iOS opens the link in Gainer; without it the edge answers `/accept-invitation` with a static hint page.

Apple fetches `/.well-known/apple-app-site-association` through its CDN and caches it. Roll out edge and backend first, check that the file lists `applinks` for `/accept-invitation`, and only then distribute an app build with the `applinks:` entitlement:

```sh
curl -fsS https://gainer.markfort.xyz/.well-known/apple-app-site-association
```

Verify a new link on a physical iPhone with the TestFlight build, once with Gainer closed and once with it running. Apple may serve the new file only after some time.

### Pre-migration backup

`deploy-release.sh` checks for pending migrations after pulling the images and before `up`:

1. `docker compose … run --rm migrator --check-pending` runs the **new** migrator image in check mode. It applies nothing, prints only the IDs of the migrations the database lacks and exits with 0 (nothing pending), 3 (migrations pending) or another code on failure. It starts PostgreSQL if it is not running.
2. Exit 0: no backup, the log says `No pending migrations, skipping pre-migration backup.` Pure code deploys take no longer.
3. Exit 3: a backup runs through the backup service with `BACKUP_EXTRA_TAG=pre-migration`. Its snapshot carries the tags `gainer-vps` and `pre-migration` and follows the normal retention: `keep-daily` keeps only the newest snapshot per day (UTC). It therefore stays only while no later backup runs on the same day. Two cases lose it within hours: a deploy with migrations before the 03:30 timer run of that day, and a second deploy with migrations on the same day (only the state before the second migration remains). If you may need the state before such a migration for longer, restore it into a separate database the same day (see [Manual backup and restore](#manual-backup-and-restore)). Keeping tagged snapshots indefinitely (`--keep-tag`) was rejected because the repository would grow without limit.
4. If the backup or the check fails, the deployment stops before the migrator or the new API starts. The `ERR` trap restores the previous image references and keeps the previous release running.

Backups wait up to 10 minutes for a concurrent run (daily timer or another deploy backup) instead of failing on the restic lock. The deploy job therefore has a 30-minute timeout.

Emergency switch: if the backup storage is down and a migration must still go out, add `GAINER_SKIP_PRE_MIGRATION_BACKUP=1` to `/etc/gainer/deployment.env` by hand on the VPS. The deploy then skips the backup and logs a `WARNING` that it migrates without one. Remove the line again right after this deployment; there is deliberately no workflow input for it. Only the exact value `1` counts.

For a manual deploy with the commands at the start of this section, run the same check and, on exit 3, the backup before `up`:

```sh
docker compose --project-name gainer --env-file /etc/gainer/deployment.env -f deploy/compose.yaml run --rm migrator --check-pending
docker compose --project-name gainer --env-file /etc/gainer/deployment.env -f deploy/compose.yaml --profile operations run --rm -e BACKUP_EXTRA_TAG=pre-migration backup
```

### Release images and full disk

After the health check passes and `/srv/gainer/current` points to the new release, `deploy-release.sh` removes old Gainer images. It keeps the tags of the current and the previous release: those in `/etc/gainer/deployment.env`, in its backup from before the deploy, and `sha-<previous release>`. Every other tag of `ghcr.io/playskyhd/gainer-*` is removed with `docker image rm` without `-f`; the log lists each one as `Removed old image …`. A failed removal only logs a `WARNING` and the deploy stays successful. Images of other repositories (PostgreSQL, other projects on the host) and volumes are never touched. A failed deploy rolls back and removes nothing.

Consequence for rollbacks: going back one release needs no pull. Going back further pulls the images from GHCR again, which the `Deploy production` dispatch with the older commit does anyway.

Container logs are capped as well: every service in `deploy/compose.yaml` uses the `json-file` driver with `max-size: 10m` and `max-file: 5` (the `x-logging` anchor), so a crash loop keeps at most 50 MB of logs per container. `docker compose logs` still works but only reaches back that far. `scripts/Test-DeploymentTopology.ps1` fails in CI for a service without this rotation. Changing the logging settings recreates the containers on `up -d`: the first deploy with the cap restarts all running containers once, including `postgres`, inside `up -d --wait`. The health check and rollback cover this, and volumes stay. To check a container: `docker inspect gainer-postgres-1 --format '{{json .HostConfig.LogConfig}}'`. The host journal is separate (`journalctl --vacuum-size` below).

Full disk: the symptoms are `No space left on device` in the PostgreSQL log, a crash loop of the database, `57P03` in the API log and `503` from `/health/ready` while `/health/live` stays `200`. To free space:

```sh
df -h /
docker system df
docker image ls 'ghcr.io/playskyhd/gainer-*'
grep '_IMAGE=' /etc/gainer/deployment.env   # tags in use, keep these
docker image rm ghcr.io/playskyhd/gainer-api:sha-<old>   # repeat per old tag and repository
journalctl --vacuum-size=500M
```

Never use `--volumes`, `docker volume prune`, `docker system prune --volumes` or `docker compose down -v`: the volumes hold the database and the data-protection keys. Avoid a global `docker image prune -a`: it also removes images of other projects on the host. PostgreSQL usually recovers by itself once space is free; check `/health/ready` afterwards.

### Correct exercise muscles

The operator can correct the primary and secondary muscles of their own custom exercises without database access. Never use a raw SQL `UPDATE`: it bypasses the sync change feed, so devices never receive the change and can overwrite it. The API image's `--apply-exercise-muscles` command updates each exercise through the regular custom-exercise update, raises its version and writes one change-feed batch.

Scope (documented exception in `.agents/instructions/security.instructions.md`): only the operator's own account (Identity role `AccountOwner`), only the muscle assignment of its own exercises. Any other account is rejected, including admins promoted in the app, who have `AccountOperator` only.

The GitHub workflow `admin-exercise-muscles.yml` has been removed. The command still exists in the API image and reads its payload from standard input or `GAINER_EXERCISE_MUSCLE_FIX`. Run it only manually on the server, never while a deployment is queued or running, and only after all devices have synced: a pending local edit of the same exercise becomes a conflict. Delete any leftover repository secret `EXERCISE_MUSCLE_FIX` (it holds an email address and exercise names). An automated path needs a decision and its own documentation here.

### Löschanfragen

Ein Admin löscht ein Konto in der App unter Mehr → Kontoverwaltung. Gelöscht werden nur deaktivierte fremde Konten; die Löschung zeigt keine Fitnessdaten. Es gibt keinen Server-Befehl dafür.

**Anfragen aus der App:** Wählt eine Person „Konto löschen …“ oder widerruft sie die Einwilligung in Gesundheitsdaten, sperrt Gainer das Konto sofort. Die Kontoverwaltung zeigt es oben mit „Löschung angefordert“ und dem Grund (`deletion_requested` bzw. `consent_withdrawn`), und Admins sehen in der App den Hinweis „1 Konto wartet auf Löschung“. Solche Konten zeitnah löschen: Schritt 1 und 2 entfallen, weil die Anfrage aus der angemeldeten App kam und das Konto schon gesperrt ist; weiter mit Schritt 3. Die Zeile mit Datum und Grund aus der Kontoverwaltung vor dem Löschen notieren, sie ersetzt die beantwortete Mail in der Löschliste. Eine Antwort-Mail ist optional. Reaktiviert ein Admin das Konto stattdessen, verschwindet die Markierung. Nach einem Widerruf (`consent_withdrawn`) muss die Person in der App erneut einwilligen; nach `deletion_requested` gilt ihre Einwilligung weiter.

1. **Anfrage prüfen:** Die Mail muss von der Adresse des Kontos kommen. Sonst nur an diese Adresse zurückfragen und nichts löschen.
2. **Deaktivieren:** In der Kontoverwaltung den Schalter des Kontos ausschalten. Die Geräte der Person zeigen dann „Dieses Konto ist gesperrt.“
3. **Endgültig löschen:** In der Zeile des deaktivierten Kontos „Endgültig löschen …“ wählen und bestätigen. Gainer löscht alle Daten des Kontos aus der Datenbank, widerruft Sitzungen, Passkeys und MCP-Verbindungen und meldet Strava ab, soweit Strava erreichbar ist. Das API-Log enthält dazu nur „Account <GUID> deleted at <Zeitpunkt>“ und, falls die Abmeldung bei Strava scheitert, „Strava could not be disconnected for account <GUID> …“; beide Einträge bleiben bis zur Rotation auf dem Server und, falls angebunden, bis zu 8 Tage in Loki.
4. **Antworten** mit der Vorlage unten, innerhalb eines Monats nach Eingang der Anfrage.
5. **Löschliste:** Die beantwortete Mail mit Datum aufbewahren. Die beantworteten Anfragen sind die Löschliste; eine eigene Liste mit Mail-Adressen gibt es nicht.

**Nach jeder Wiederherstellung** aus einem Backup (siehe [Manual backup and restore](#manual-backup-and-restore)): Alle beantworteten Löschanfragen ab dem Zeitpunkt des Snapshots heraussuchen und die betroffenen Konten erneut deaktivieren und löschen, bevor die wiederhergestellte Datenbank produktiv genutzt wird.

**Grenzen:**

- Backups enthalten die Daten noch bis zu 12 Monate (Retention 7/5/12 in `deploy/scripts/backup.sh`). Wer `BACKUP_KEEP_MONTHLY` über 12 setzt, muss die Angabe auf `/datenschutz` (`deploy/Caddyfile`) und in der Textvorlage anpassen.
- Die Geräte der Person löschen ihre lokale Kopie beim nächsten Kontakt mit dem Server. Dafür bleiben Sitzungs-ID, Token-Hashes und Konto-GUID bis zu 90 Tage gespeichert. War ein Gerät länger offline oder ist darauf inzwischen ein anderes Konto angemeldet, bleibt die lokale Kopie, bis die App entfernt wird. Deshalb zeitnah nach dem Deaktivieren löschen: Liegen mehr als 90 Tage dazwischen, erfahren die Geräte von der Löschung nichts mehr.
- Bereits an Strava oder einen verbundenen KI-Assistenten übertragene Daten löscht Gainer dort nicht.

Textvorlage:

```text
Hallo,

dein Gainer-Konto und alle zugehörigen Daten sind seit <Datum> aus der Gainer-Datenbank gelöscht. Sitzungen, Passkeys und verbundene Apps sind damit ungültig.

- Verschlüsselte Sicherungen enthalten die Daten noch bis zu 12 Monate und werden danach automatisch überschrieben. Wird eine Sicherung wiederhergestellt, lösche ich dein Konto erneut.
- Betriebsprotokolle können die Kennung deines Kontos noch enthalten, bis sie nach den Fristen der Datenschutzerklärung gelöscht werden.
- Die App auf deinen Geräten löscht ihre lokale Kopie, sobald sie sich das nächste Mal mit dem Server verbindet. War ein Gerät länger als 90 Tage offline, entferne die App bitte selbst.
- Daten, die du an Strava oder einen KI-Assistenten übertragen hast, löschst du bitte dort.

Viele Grüße
```

## Backup and isolated restore

The backup job stores restic snapshots in an S3-compatible bucket. Restic encrypts data client-side with `restic_password`; the provider's encryption at rest is an additional layer. The backup job publishes no port. `backup.sh` and `restore.sh` accept only `s3:` repositories and exit with 64 for anything else, including the former `azure:` and `rclone:` repositories.

The old Azure Blob repository no longer exists, and its snapshots are lost. The first run against the new bucket initialises a fresh repository.

### Backup storage (Backblaze B2)

Backblaze B2 hosts the bucket through its S3 API; the first 10 GB of storage and downloads up to three times the stored volume are free. Cloudflare R2 works without code changes; only `RESTIC_REPOSITORY` and the keys differ.

1. Create a **private** bucket, for example `gainer-backups`.
2. Create an application key restricted to this bucket with read and write access. Note the key ID and the application key; B2 shows the key only once.
3. Read the bucket's S3 endpoint from the bucket details, for example `s3.eu-central-003.backblazeb2.com`.
4. Store the key ID in `/etc/gainer/secrets/s3_access_key_id` and the application key in `/etc/gainer/secrets/s3_secret_access_key`, with the same owner and mode as the other secrets (see [Host preparation](#host-preparation)). Write them without a trailing newline and without shell history, for example `systemd-ask-password 'B2 key ID:' | tr -d '\n' > /etc/gainer/secrets/s3_access_key_id && chmod 0444 /etc/gainer/secrets/s3_access_key_id`.
5. Set `RESTIC_REPOSITORY=s3:https://<endpoint>/<bucket>/vps` in `/etc/gainer/deployment.env`, for example `s3:https://s3.eu-central-003.backblazeb2.com/gainer-backups/vps`. Remove the former Azure storage account variable and SAS secret file.

Restic reads S3 keys only from the environment. The scripts read the two secret files and export `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` themselves; for a manual `restic` command inside the backup container, export them the same way.

### Daily timer

`deploy/systemd/gainer-backup.service` runs the backup once through Compose with `--project-name gainer`, so it uses the stack's networks and volumes. It reads the compose file through `/srv/gainer/current` and therefore always follows the active release. `gainer-backup.timer` starts it daily at 03:30 with up to 15 minutes random delay and catches up a run missed while the host was off.

Every deploy uploads both units to `/srv/gainer/releases/<commit>/deploy/systemd/` but does not install them. Install them once as root, after a deploy:

```sh
install -m 0644 /srv/gainer/current/deploy/systemd/gainer-backup.* /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now gainer-backup.timer
systemctl list-timers gainer-backup.timer
```

If a release changes the units, copy them again and run `systemctl daemon-reload`. Check a run with `systemctl status gainer-backup.service` and `journalctl -u gainer-backup.service`.

Before the dump, `backup.sh` checks the repository with `restic cat config --no-lock` for at most 60 seconds, so a concurrent run's lock does not affect the check. Only a missing repository in a reachable bucket leads to `restic init`. A missing bucket, wrong keys or an unreachable endpoint fail the run with restic's message in the journal, for example `The specified bucket does not exist`. Check that `RESTIC_REPOSITORY` holds the endpoint and the bucket **name**, not the B2 bucket ID, and that the key files belong to a key for this bucket.

### Manual backup and restore

Run a backup by hand, for example to initialise the repository after setup:

```sh
systemctl start gainer-backup.service
# or directly:
docker compose --project-name gainer --env-file /etc/gainer/deployment.env -f /srv/gainer/current/deploy/compose.yaml --profile operations run --rm backup
```

Snapshots use the fixed restic host `gainer-vps`, so retention (`BACKUP_KEEP_*`) groups them and removes expired ones.

Quarterly, restore into a separate database, never over production:

```sh
docker compose --project-name gainer --env-file /etc/gainer/deployment.env -f /srv/gainer/current/deploy/compose.yaml --profile operations run --rm --entrypoint /usr/local/bin/restore.sh backup
```

The target is `RESTORE_DATABASE`, default `gainer_restore`; choose another with `-e RESTORE_DATABASE=<name>`. `PGDATABASE` names only the source. The script creates a missing target and exits with 64 before touching anything if the target is empty, not `^[a-z_][a-z0-9_]{0,62}$`, the source database, `postgres` or `template0`/`template1`.

To restore the state from before a failed or wrong migration, find the pre-migration snapshot and pass its ID. Inside the backup container (export the S3 keys first, see [Backup storage](#backup-storage-backblaze-b2)):

```sh
restic snapshots --host gainer-vps --tag pre-migration
```

Then restore it into a separate database as above with `-e RESTIC_SNAPSHOT=<id>`; without it the restore takes the latest snapshot. Compare the restored database before you switch anything over: a data rollback is always a deliberate manual step, never automatic. Before using a restored database in production, delete again every account from the answered deletion requests since the snapshot time (see [Löschanfragen](#löschanfragen)).

Record identity/tracking/training/sync counts and the latest migration printed by the restore script. Recover Data Protection keys only after verifying the isolated database. Host-Caddy certificates are reissuable and are not part of this application backup.

## Local restore drill

`scripts/Test-BackupRestoreDrill.sh` runs the whole cycle locally with Docker and no cloud access. It starts a local S3 emulator in its own Docker network, creates a bucket, and backs up a migrated database with synthetic rows three times into `s3:http://<emulator>:8333/<bucket>/drill` with per-run test keys. It checks that a missing bucket fails within the time limit without creating it, that only the first run initialises the repository, that retention expires a snapshot, restores into a separate database, compares row counts, checks the restore guards and checks that `backup.sh` refuses `azure:` and `rclone:` repositories and invalid `BACKUP_EXTRA_TAG` values. It also runs `migrator --check-pending` against the empty and the migrated database and checks that a `pre-migration` backup carries both tags. `scripts/Test-DeployReleasePreMigration.sh` checks the control flow of the pre-migration backup and the image cleanup in `deploy-release.sh` with a stubbed `docker`. The job `backup` in `ci.yml` runs both for changes under `deploy/`, to migrations or in the migrator (`scripts/ci_changes.py`) and in the weekly scheduled run of `ci.yml`, and also checks the systemd units with `systemd-analyze verify`.

The emulator is SeaweedFS (`weed mini`), pinned by digest: MinIO no longer publishes container images. The development AppHost models the same emulator as `backup-storage` with the S3 endpoint `s3`, the admin console `console` (user `gainer-dev`, password from the generated secret parameter `backup-storage-secret-key`), the bucket `gainer-backups` and the persistent volume `gainer-seaweedfs-data`. Never use emulator keys or its HTTP endpoint in production.

## Monitoring, incidents, and rollback

- Strava export: create an API application at https://www.strava.com/settings/api with the Authorization Callback Domain set to the public API host. Put `STRAVA_CLIENT_ID`, `STRAVA_CLIENT_SECRET` and `STRAVA_CALLBACK_URL` (`https://<host>/api/v1/integrations/strava/callback`) into `/etc/gainer/deployment.env`. Leaving id or secret empty keeps Strava off and the app says so. Tokens are encrypted with the data-protection keys, so losing the key volume asks every user to connect Strava again. The export worker runs inside the API; a Strava outage only delays exports.
- Alert on `/health/ready`, restart loops, disk capacity, certificate renewal, backup age, and restore failures. PostgreSQL or schema failure makes readiness fail. Invalid OpenAI, meal-estimation or image-limit configuration makes readiness fail, and so do invalid screenshot-import (`TrainingImport`) or muscle-suggestion (`MuscleSuggestion`) limits (1 to 1,000 requests per user and day, 1 to 32 concurrent); a transient OpenAI outage degrades online meal estimation, nutrition label scans, muscle suggestions and training screenshot imports while manual nutrition tracking and reusable meals remain available.
- `/health/ready` also validates the Open Food Facts URL, required contact identity and bounded request settings. It intentionally does not issue a product request, so a transient provider outage degrades lookup/search while manual and offline diary entry remain available.
- Keep structured logs at `Information`. Never enable request-body logging. Configure OTLP only to an internal endpoint.
- Do not add outbound URL paths or query strings to logging or tracing: they may contain food search text or a barcode. The application exports only the provider authority for outbound HTTP spans.
- Before deployment, record current API, migrator, and edge image digests. On a failed health check, restore all three previous immutable references in `/etc/gainer/deployment.env` and run `docker compose up -d --wait` again.
- Follow expand/contract migrations: deploy additive schema before new code and remove old columns only after every rollback candidate no longer uses them.
- Never run `docker compose down -v` in production. Rollbacks change image references, not volumes.

### Log dashboard (Loki and Grafana)

Loki, Alloy and Grafana are not part of the deployment. The operator runs Loki and Grafana on their own devices, reachable only over a private network: the privacy page promises exactly that. A rented server or a hosted service (for example Grafana Cloud) needs the page changed first. Three roles are involved:

- **API host:** Grafana Alloy reads the Docker logs of the Compose service `api` and pushes them to the log proxy.
- **Log proxy:** reachable from the API host only over a private network (for example Tailscale or WireGuard, with an access rule that allows only the proxy port). It accepts nothing but `POST /loki/api/v1/push`, requires Basic Auth and forwards to Loki. Loki itself listens on loopback only.
- **Loki:** runs single-tenant with `auth_enabled: false`, which is safe only because it listens on loopback and the proxy is the sole way in; with the default `auth_enabled: true` pushes and queries without `X-Scope-OrgID` fail with `401 no org id`. It keeps logs for 7 days with the configuration below (`retention_period: 168h`, compactor with retention and `delete_request_store`, `tsdb` schema `v13` with a 24h index period). Every data path, including chunks and the compactor state with its deletion markers, lies under `/var/lib/loki`; Loki's example config keeps chunks under `/tmp`, so do not merge it with that file. The compactor deletes chunks asynchronously (default `retention_delete_delay` 2h), so entries are gone at the latest after 8 days as long as Loki runs. Keep the Loki service enabled and `/var/lib/loki` (chunks, index, compactor state and delete requests) on persistent storage; after a longer outage check that old chunks are gone. The privacy page promises this limit; a longer retention needs the page changed first.
- **Grafana:** queries Loki as a data source and shows the dashboard. Run it on the Loki host and use the loopback address as data source URL. On a separate host it needs its own private read path to Loki; the push-only proxy does not serve queries.

Loki configuration (checked with Loki 3.7 `-verify-config`); the `from` date only has to lie before the first push:

```yaml
auth_enabled: false

server:
  http_listen_address: 127.0.0.1
  http_listen_port: 3100
  grpc_listen_address: 127.0.0.1

common:
  instance_addr: 127.0.0.1
  path_prefix: /var/lib/loki
  storage:
    filesystem:
      chunks_directory: /var/lib/loki/chunks
      rules_directory: /var/lib/loki/rules
  replication_factor: 1
  ring:
    kvstore:
      store: inmemory

schema_config:
  configs:
    - from: 2026-01-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

limits_config:
  retention_period: 168h

compactor:
  working_directory: /var/lib/loki/compactor
  retention_enabled: true
  delete_request_store: filesystem
```

Alloy on the API host: only the Compose service `api` with the label `service_name` set to `gainer-api`. Keep the password out of the config file, for example as a root-only file that systemd hands over with `LoadCredential`. Alloy needs the `docker` group to read container logs, which grants broad rights on the host; the discovery filter limits what it collects.

```alloy
discovery.docker "gainer_api" {
  host = "unix:///var/run/docker.sock"
  filter {
    name   = "label"
    values = ["com.docker.compose.project=gainer"]
  }
  filter {
    name   = "label"
    values = ["com.docker.compose.service=api"]
  }
}

loki.source.docker "gainer_api" {
  host       = "unix:///var/run/docker.sock"
  targets    = discovery.docker.gainer_api.targets
  labels     = { service_name = "gainer-api" }
  forward_to = [loki.write.logs.receiver]
}

loki.write "logs" {
  endpoint {
    url = "http://<log-proxy>:<port>/loki/api/v1/push"
    basic_auth {
      username      = "<user>"
      password_file = "/run/credentials/alloy.service/loki-password"
    }
  }
}
```

Checks from the API host: a `POST` to the push URL without credentials returns `401`, with credentials and a valid test stream `204`. Any other path on the proxy returns `404`. In Grafana, **Explore** with `{service_name="gainer-api"}` then shows the API logs.

Dashboards: import both files under **Dashboards → New → Import** and choose the Loki data source. Importing a file again replaces the older version.

- `deploy/grafana/gainer-api.json` („Gainer API“, last 24 hours) shows load, errors and response times. Its request panels read the request completion line (method, route template, status, duration) and exclude `/health/live` and `/health/ready`. „Fehlerhafte Endpunkte“ leaves out 401, because every app renews its expired access token that way. „Letzter API-Start“ reads the start line of the host and says „nicht im Zeitraum“ when the API started earlier. Both kinds of query require level, category and event id at the start of the line, so other lines with the same text do not count; if you change the category or event id of one of these lines, change the dashboard with it. „Letzte Warnungen und Fehler“ and „Meldungen je Kategorie“ show only level, category, event id and counts, never the message, because messages can carry account ids or Strava response excerpts; read the full line in **Explore**.
- `deploy/grafana/gainer-usage.json` („Gainer Nutzung“, last 7 days) shows active users, used functions, AI calls with tokens and Strava exports.

No panel groups by account, correlation or trace id. Both fit a 1080p screen in kiosk mode without scrolling. For a wall monitor add them to a playlist under **Dashboards → Playlists** and start it in **Kiosk** mode (or append `?kiosk` to the dashboard URL).

The usage numbers come from two lines the API writes one minute after its start and then every 15 minutes:

```text
Usage accounts: total 14; new_30d 2; active_24h 8; active_7d 11; active_30d 13; app_24h 8; app_7d 11; assistant_24h 2; assistant_7d 4
Usage counter: mcp get_overview ok; count 12; total_ms 2004
```

- An account is active when the app or a connected assistant signed in or renewed its access within the window; access tokens last 15 minutes. Disabled accounts and open invitations do not count. Signing in deletes the account's ended sessions, so an assistant that was disconnected can drop out of the numbers before its window ends. The database computes the 30 days, so they are right although Loki keeps 7.
- Counters are sums since the previous report (`mcp` tool calls, `sync` stored or rejected changes, `strava` finished exports). A normal stop writes the open ones; a crash loses at most 15 minutes. Names a client sent that the server does not know appear as `unknown`.
- Never add an account id or entered values to these lines: the privacy page promises sums only. The dashboard parses their wording, so change both together.

SQL command logs (`Microsoft.EntityFrameworkCore.Database.Command`) are at `Warning` in production (`appsettings.Production.json`), so Loki receives no line per query. Other categories keep their levels from `appsettings.json`. Production also writes every console entry on a single line (`Logging:Console:FormatterOptions:SingleLine`), so a warning or error reaches Loki as one entry with its message and exception instead of a bare `warn:`/`fail:` header.

## Rewriting main history

Only on an explicit operator decision.

- Back up with `git clone --mirror` first and rewrite in a separate clone. Do not use `--prune-empty`; it drops intentionally empty commits such as "ci: trigger checks".
- Compare the number of commits and merges and the subject lines before and after.
- Merge or close open pull requests first. GitHub closes them on the force-push and does not reopen them.
- Disable the ruleset only for the push, push with `git push --force-with-lease=main:<old-sha>` and re-enable the ruleset immediately.
- `refs/pull/*` keep old commits visible on GitHub; only GitHub Support can remove them.
