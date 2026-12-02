#!/bin/sh
set -eu

: "${RESTIC_REPOSITORY:?RESTIC_REPOSITORY is required}"
: "${RESTIC_PASSWORD_FILE:?RESTIC_PASSWORD_FILE is required}"
: "${POSTGRES_PASSWORD_FILE:?POSTGRES_PASSWORD_FILE is required}"
case "$RESTIC_REPOSITORY" in
  s3:*) : ;;
  *)
    echo "RESTIC_REPOSITORY must use the s3: backend, e.g. s3:https://<endpoint>/<bucket>/<path>." >&2
    exit 64
    ;;
esac
# Optional second tag, e.g. pre-migration from deploy-release.sh. Checked before anything is dumped.
extra_tag="${BACKUP_EXTRA_TAG:-}"
case "$extra_tag" in
  *[!a-z0-9-]*) extra_tag_valid=false ;;
  *) [ "${#extra_tag}" -le 32 ] && extra_tag_valid=true || extra_tag_valid=false ;;
esac
if [ "$extra_tag_valid" != true ]; then
  echo "BACKUP_EXTRA_TAG must match ^[a-z0-9-]{1,32}\$ or be unset." >&2
  exit 64
fi
# restic reads S3 keys only from the environment; the Docker secrets provide them as files.
AWS_ACCESS_KEY_ID="$(cat "${S3_ACCESS_KEY_ID_FILE:?S3_ACCESS_KEY_ID_FILE is required}")"
AWS_SECRET_ACCESS_KEY="$(cat "${S3_SECRET_ACCESS_KEY_FILE:?S3_SECRET_ACCESS_KEY_FILE is required}")"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
PGPASSWORD="$(cat "$POSTGRES_PASSWORD_FILE")"
export PGPASSWORD

# Check the repository before dumping. restic exits with 10 only when the repository does not
# exist; a missing bucket, wrong keys or an unreachable endpoint are retried for many minutes, so
# the check is limited to 60 seconds and restic's own messages stay visible in the journal. Any
# other result must not reach `restic init`, which would even create a missing bucket. --no-lock
# keeps a concurrent run's lock out of the check; restic exits with 11 for a locked repository
# otherwise. backup and forget below wait for that lock instead.
code=0
timeout 60 restic cat config --no-lock >/dev/null || code=$?
case "$code" in
  0) : ;;
  10) restic init ;;
  *)
    echo "restic cannot open the repository (exit $code). Check RESTIC_REPOSITORY (endpoint and bucket name, not the bucket ID) and the S3 keys." >&2
    exit "$code"
    ;;
esac

work=/work/gainer-backup
rm -rf "$work"
mkdir -p "$work"

pg_dump \
  --host="${PGHOST:-postgres}" \
  --port="${PGPORT:-5432}" \
  --username="${PGUSER:-gainer}" \
  --dbname="${PGDATABASE:-gainer}" \
  --format=custom \
  --file="$work/database.dump"

tar -C /source -czf "$work/persistent-keys.tar.gz" data-protection
# A fixed host: every `compose run` gets a new container id as hostname, and forget groups by
# host and paths, so without it each snapshot would form its own group and never expire.
# The extra tag does not change the forget filter: tagged snapshots follow the normal retention.
# --retry-lock waits for a concurrent run (the daily timer or a deploy backup) instead of failing.
set -- --tag gainer-vps
if [ -n "$extra_tag" ]; then
  set -- "$@" --tag "$extra_tag"
fi
restic backup "$work" --retry-lock 10m --host gainer-vps "$@"
restic forget --retry-lock 10m --host gainer-vps --tag gainer-vps --keep-daily "${BACKUP_KEEP_DAILY:-7}" --keep-weekly "${BACKUP_KEEP_WEEKLY:-5}" --keep-monthly "${BACKUP_KEEP_MONTHLY:-12}" --prune
rm -rf "$work"
