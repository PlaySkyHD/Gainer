#!/usr/bin/env bash
# Restore drill for deploy/scripts/backup.sh and restore.sh without cloud access.
#
# Builds the backup and migrator images, migrates a throwaway source database, writes synthetic
# rows, backs it up three times into a restic repository on a local S3 emulator (SeaweedFS) and
# restores it into a separate database. It also checks retention, that restore.sh refuses the
# source database and invalid names, and that backup.sh refuses every backend except s3:.
# Everything runs in Docker on its own network and is removed on exit.
#
# Usage: scripts/Test-BackupRestoreDrill.sh (needs Docker with Compose and python3).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
compose_file="${repo_root}/deploy/compose.yaml"
postgres_image="$(awk '/image: postgres:/ { print $2; exit }' "${compose_file}")"
backup_image=gainer-backup:local
migrator_image=gainer-migrator:local
source_database=gainer_drill_source
restore_database=gainer_restore_drill
backup_uid=1654
# S3 emulator: MinIO no longer publishes container images, so the drill uses SeaweedFS, as the
# development AppHost does (src/Gainer.AppHost/Program.cs). Pinned to the multi-arch index digest.
s3_image=chrislusf/seaweedfs:4.56@sha256:01e431db4f26c46be5c9a038e52931e7a067066b4d1fa3cbf08f720481f8466d
bucket=gainer-drill

prefix="gainer-backup-drill-$$"
network="${prefix}"
postgres_container="${prefix}-postgres"
s3_container="${prefix}-s3"
scratch="$(mktemp -d)"

cleanup() {
    docker rm --force --volumes "${postgres_container}" "${s3_container}" >/dev/null 2>&1 || true
    docker network rm "${network}" >/dev/null 2>&1 || true
    rm -rf "${scratch}"
}
trap cleanup EXIT

fail() {
    echo "DRILL FAILED: $*" >&2
    exit 1
}

random_secret() {
    head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'
}

echo "==> Building backup and migrator images"
# Compose needs these values only to render the file; the drill uses none of them.
env -u GAINER_BACKUP_IMAGE -u GAINER_MIGRATOR_IMAGE \
GAINER_SECRETS_DIR="${scratch}/unused" \
RESTIC_REPOSITORY=s3:http://unused/unused \
OPENFOODFACTS_CONTACT_EMAIL=drill@example.invalid \
    docker compose -f "${compose_file}" --profile operations build backup migrator

# Test secrets are generated per run and never printed. The containers run as other users,
# so the files must be world-readable; the scratch directory itself stays private.
mkdir -p "${scratch}/secrets" "${scratch}/data-protection"
random_secret >"${scratch}/secrets/postgres_password"
random_secret >"${scratch}/secrets/restic_password"
random_secret >"${scratch}/secrets/s3_access_key_id"
random_secret >"${scratch}/secrets/s3_secret_access_key"
echo "synthetic drill key" >"${scratch}/data-protection/drill-key.xml"
chmod 0755 "${scratch}/secrets" "${scratch}/data-protection"
chmod 0644 "${scratch}/secrets/"* "${scratch}/data-protection/drill-key.xml"
postgres_secret=(--volume "${scratch}/secrets/postgres_password:/run/secrets/postgres_password:ro")

docker network create "${network}" >/dev/null

echo "==> Starting the S3 emulator with bucket ${bucket}"
# The emulator takes its only access key from the environment; values come from the secret files,
# so they never appear on a command line.
docker run --detach --name "${s3_container}" --network "${network}" --network-alias s3 \
    --env-file <(printf 'AWS_ACCESS_KEY_ID=%s\nAWS_SECRET_ACCESS_KEY=%s\n' \
        "$(cat "${scratch}/secrets/s3_access_key_id")" "$(cat "${scratch}/secrets/s3_secret_access_key")") \
    --security-opt no-new-privileges:true \
    "${s3_image}" mini -dir=/data -bucket="${bucket}" -webdav=false -admin.ui=false >/dev/null
s3_ready() {
    echo s3.bucket.list | docker exec --interactive "${s3_container}" weed shell -master=localhost:9333 2>/dev/null \
        | grep -q "^ *${bucket}[[:space:]]" \
        && docker exec "${s3_container}" wget --quiet --output-document=/dev/null http://127.0.0.1:8333/healthz
}
for _attempt in $(seq 1 60); do
    if s3_ready; then
        break
    fi
    sleep 1
done
s3_ready || fail "the S3 emulator did not create bucket ${bucket}."

echo "==> Starting PostgreSQL (${postgres_image})"
docker run --detach --name "${postgres_container}" --network "${network}" --network-alias postgres \
    --env POSTGRES_USER=gainer \
    --env POSTGRES_DB="${source_database}" \
    --env POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password \
    "${postgres_secret[@]}" \
    --security-opt no-new-privileges:true \
    "${postgres_image}" >/dev/null
# During initialisation the server listens on the socket only; TCP readiness means it is done.
for _attempt in $(seq 1 60); do
    if docker exec "${postgres_container}" pg_isready --quiet --host=127.0.0.1 --username=gainer \
        --dbname="${source_database}"; then
        break
    fi
    sleep 1
done
docker exec "${postgres_container}" pg_isready --quiet --host=127.0.0.1 --username=gainer \
    --dbname="${source_database}" || fail "PostgreSQL did not become ready."

sql() {
    local database="$1"
    shift
    docker exec --interactive "${postgres_container}" \
        psql --username=gainer --dbname="${database}" --set=ON_ERROR_STOP=1 --quiet --tuples-only --no-align "$@"
}

echo "==> Migrating ${source_database}"
docker run --rm --network "${network}" \
    --env Database__Host=postgres \
    --env Database__Port=5432 \
    --env Database__Name="${source_database}" \
    --env Database__Username=gainer \
    --env Database__PasswordFile=/run/secrets/postgres_password \
    "${postgres_secret[@]}" \
    --read-only --tmpfs /tmp --security-opt no-new-privileges:true \
    "${migrator_image}"

echo "==> Writing synthetic rows"
sql "${source_database}" <<'SQL'
INSERT INTO identity.users
    ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed",
     "SecurityStamp", "ConcurrencyStamp", "PhoneNumberConfirmed", "TwoFactorEnabled",
     "LockoutEnabled", "AccessFailedCount", "IsActive")
VALUES
    ('00000000-0000-4000-8000-000000000001', 'drill-one@example.invalid', 'DRILL-ONE@EXAMPLE.INVALID',
     'drill-one@example.invalid', 'DRILL-ONE@EXAMPLE.INVALID', true,
     'drill-stamp-1', 'drill-concurrency-1', false, false, true, 0, true),
    ('00000000-0000-4000-8000-000000000002', 'drill-two@example.invalid', 'DRILL-TWO@EXAMPLE.INVALID',
     'drill-two@example.invalid', 'DRILL-TWO@EXAMPLE.INVALID', true,
     'drill-stamp-2', 'drill-concurrency-2', false, false, true, 0, true);

INSERT INTO tracking.body_goals
    ("Id", "UserId", "Kind", "StartWeightKg", "TargetWeightKg", "StartDate", "TargetDate",
     "Version", "CreatedAtUtc")
VALUES
    ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001', 'Bulk',
     70.00, 75.00, DATE '2026-01-01', DATE '2026-06-30', 1, now());
SQL

# One line per check table, as restore.sh prints them.
row_counts() {
    local database="$1"
    sql "${database}" --command="
        SELECT (SELECT COUNT(*) FROM identity.users) || ' '
            || (SELECT COUNT(*) FROM tracking.body_goals) || ' '
            || (SELECT COUNT(*) FROM training.workouts) || ' '
            || (SELECT COUNT(*) FROM sync.processed_mutations)"
}
source_counts="$(row_counts "${source_database}")"
echo "Source counts (users goals workouts mutations): ${source_counts}"
[[ "${source_counts}" == "2 1 0 0" ]] || fail "unexpected source counts: ${source_counts}"

# Same hardening as the backup service in deploy/compose.yaml. A caller may set container_timeout
# (seconds) so a hanging run cannot block the drill; 0 means no limit. Such a caller also passes
# --init: the script runs as PID 1 and would ignore the SIGTERM that docker run forwards.
backup_container() {
    timeout "${container_timeout:-0}" docker run --rm --network "${network}" \
        --read-only \
        --tmpfs "/tmp:uid=${backup_uid},gid=${backup_uid}" \
        --tmpfs "/work:uid=${backup_uid},gid=${backup_uid}" \
        --tmpfs "/restore:uid=${backup_uid},gid=${backup_uid}" \
        --security-opt no-new-privileges:true \
        --env PGHOST=postgres \
        --env PGPORT=5432 \
        --env PGDATABASE="${source_database}" \
        --env PGUSER=gainer \
        --env POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password \
        --env RESTIC_REPOSITORY="s3:http://s3:8333/${bucket}/drill" \
        --env RESTIC_PASSWORD_FILE=/run/secrets/restic_password \
        --env S3_ACCESS_KEY_ID_FILE=/run/secrets/s3_access_key_id \
        --env S3_SECRET_ACCESS_KEY_FILE=/run/secrets/s3_secret_access_key \
        "${postgres_secret[@]}" \
        --volume "${scratch}/secrets/restic_password:/run/secrets/restic_password:ro" \
        --volume "${scratch}/secrets/s3_access_key_id:/run/secrets/s3_access_key_id:ro" \
        --volume "${scratch}/secrets/s3_secret_access_key:/run/secrets/s3_secret_access_key:ro" \
        --volume "${scratch}/data-protection:/source/data-protection:ro" \
        "$@"
}

restore_exit_code() {
    local target="$1"
    local code=0
    backup_container --env RESTORE_DATABASE="${target}" --entrypoint /usr/local/bin/restore.sh "${backup_image}" >&2 || code=$?
    echo "${code}"
}

echo "==> Backends other than s3: are refused"
for repository in azure:gainer-backups:/vps rclone:remote:/vps; do
    code=0
    message="$(backup_container --env RESTIC_REPOSITORY="${repository}" "${backup_image}" 2>&1 >/dev/null)" || code=$?
    [[ "${code}" == 64 ]] || fail "RESTIC_REPOSITORY='${repository}' exited with ${code}, expected 64."
    [[ "${message}" == *"must use the s3: backend"* ]] || fail "unclear message for '${repository}': ${message}"
    echo "RESTIC_REPOSITORY='${repository}' rejected with 64"
done

echo "==> A missing bucket fails fast"
# restic retries a missing bucket for many minutes; backup.sh must stop after its 60-second check,
# show restic's message and not let `restic init` create the bucket. container_timeout only keeps
# a regression from hanging the drill.
missing_bucket=gainer-drill-missing
started="$(date +%s)"
code=0
output="$(container_timeout=300 backup_container --init \
    --env RESTIC_REPOSITORY="s3:http://s3:8333/${missing_bucket}/drill" "${backup_image}" 2>&1)" || code=$?
elapsed=$(($(date +%s) - started))
echo "Missing bucket: exit ${code} after ${elapsed}s"
[[ "${code}" != 0 ]] || fail "backup.sh succeeded against the missing bucket ${missing_bucket}."
((elapsed <= 120)) || fail "backup.sh needed ${elapsed}s for the missing bucket, expected at most 120s."
[[ "${output}" == *"The specified bucket does not exist"* ]] || fail "restic's message is missing: ${output}"
[[ "${output}" == *"RESTIC_REPOSITORY"* ]] || fail "the hint on RESTIC_REPOSITORY is missing: ${output}"
for secret_file in restic_password s3_access_key_id s3_secret_access_key postgres_password; do
    [[ "${output}" != *"$(cat "${scratch}/secrets/${secret_file}")"* ]] || fail "the output contains ${secret_file}."
done
if echo s3.bucket.list | docker exec --interactive "${s3_container}" weed shell -master=localhost:9333 2>/dev/null \
    | grep -q "^ *${missing_bucket}[[:space:]]"; then
    fail "backup.sh created the bucket ${missing_bucket}."
fi

echo "==> Backup, three times on the same day"
# The first run initialises the empty repository; the later runs must not run restic init again.
first_run="$(backup_container "${backup_image}" 2>&1)" || fail "the first backup failed: ${first_run}"
[[ "${first_run}" == *"created restic repository"* ]] || fail "the first backup did not initialise the repository."
for _run in 2 3; do
    later_run="$(backup_container "${backup_image}" 2>&1)" || fail "a later backup failed: ${later_run}"
    [[ "${later_run}" != *"created restic repository"* ]] || fail "a later backup ran restic init again."
done
# Within one host/paths group, keep-daily keeps the newest snapshot of the day, and restic also
# keeps the oldest one while a policy bucket is still unfilled. Expiry therefore shows as the
# middle snapshot being removed. Random container hostnames would put every snapshot in its own
# group, and all three would remain. A run across midnight (UTC) legitimately keeps all three.
# restic reads the S3 keys from the environment only, as backup.sh exports them. The single
# quotes are deliberate: the container's shell expands the file variables.
# shellcheck disable=SC2016
snapshots="$(backup_container --entrypoint sh "${backup_image}" -c \
    'AWS_ACCESS_KEY_ID="$(cat "$S3_ACCESS_KEY_ID_FILE")" AWS_SECRET_ACCESS_KEY="$(cat "$S3_SECRET_ACCESS_KEY_FILE")" exec restic snapshots --json')"
read -r snapshot_total snapshot_vps snapshot_days < <(python3 -c '
import json, sys
snapshots = json.load(sys.stdin)
print(len(snapshots), sum(1 for s in snapshots if s.get("hostname") == "gainer-vps"),
      len({s["time"][:10] for s in snapshots}))
' <<<"${snapshots}")
echo "Snapshots: ${snapshot_total} total, ${snapshot_vps} with host gainer-vps, ${snapshot_days} day(s)"
[[ "${snapshot_vps}" == "${snapshot_total}" ]] || fail "every snapshot must use the restic host gainer-vps."
[[ "${snapshot_total}" == 2 || ("${snapshot_total}" == 3 && "${snapshot_days}" -gt 1) ]] \
    || fail "retention must remove the expired snapshot."

echo "==> Restore into ${restore_database}"
code="$(restore_exit_code "${restore_database}")"
[[ "${code}" == 0 ]] || fail "restore.sh exited with ${code}."
restored_counts="$(row_counts "${restore_database}")"
echo "Restored counts (users goals workouts mutations): ${restored_counts}"
[[ "${restored_counts}" == "${source_counts}" ]] || fail "restored counts differ from the source."

echo "==> Restore guards"
# A row written after the backup tells a rejected restore apart from one that silently
# replaced the source with the snapshot.
sql "${source_database}" <<'SQL'
INSERT INTO identity.users
    ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed",
     "SecurityStamp", "ConcurrencyStamp", "PhoneNumberConfirmed", "TwoFactorEnabled",
     "LockoutEnabled", "AccessFailedCount", "IsActive")
VALUES
    ('00000000-0000-4000-8000-000000000003', 'drill-three@example.invalid', 'DRILL-THREE@EXAMPLE.INVALID',
     'drill-three@example.invalid', 'DRILL-THREE@EXAMPLE.INVALID', true,
     'drill-stamp-3', 'drill-concurrency-3', false, false, true, 0, true);
SQL
live_counts="$(row_counts "${source_database}")"
[[ "${live_counts}" == "3 1 0 0" ]] || fail "unexpected source counts after the extra row: ${live_counts}"
for rejected in "${source_database}" "" 'x;drop' postgres template1 Gainer; do
    code="$(restore_exit_code "${rejected}")"
    [[ "${code}" == 64 ]] || fail "RESTORE_DATABASE='${rejected}' exited with ${code}, expected 64."
    echo "RESTORE_DATABASE='${rejected}' rejected with 64"
done
after_counts="$(row_counts "${source_database}")"
[[ "${after_counts}" == "${live_counts}" ]] || fail "the source database changed: ${after_counts}."

echo "Backup/restore drill passed."
