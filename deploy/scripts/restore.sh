#!/bin/sh
set -eu

: "${RESTIC_REPOSITORY:?RESTIC_REPOSITORY is required}"
: "${RESTIC_PASSWORD_FILE:?RESTIC_PASSWORD_FILE is required}"
: "${POSTGRES_PASSWORD_FILE:?POSTGRES_PASSWORD_FILE is required}"

# PGDATABASE names the source database only. The restore target is its own variable, so a
# forgotten override can never point pg_restore --clean at production.
source_database="${PGDATABASE:-gainer}"
restore_database="${RESTORE_DATABASE-gainer_restore}"
reject_target() {
  echo "Refusing to restore into '$restore_database': $1" >&2
  exit 64
}
case "$restore_database" in
  "") reject_target "RESTORE_DATABASE is empty." ;;
  *[!abcdefghijklmnopqrstuvwxyz0123456789_]*) reject_target "use only lowercase letters, digits and underscores." ;;
  [abcdefghijklmnopqrstuvwxyz_]*) : ;;
  *) reject_target "the name must start with a lowercase letter or an underscore." ;;
esac
if [ "${#restore_database}" -gt 63 ]; then
  reject_target "the name is longer than 63 characters."
fi
case "$restore_database" in
  "$source_database") reject_target "it is the source database (PGDATABASE)." ;;
  postgres | template0 | template1) reject_target "it is a PostgreSQL system database." ;;
  *) : ;;
esac
case "$RESTIC_REPOSITORY" in
  s3:*) : ;;
  *)
    echo "RESTIC_REPOSITORY must use the s3: backend, e.g. s3:https://<endpoint>/<bucket>/<path>." >&2
    exit 64
    ;;
esac
# restic reads S3 keys only from the environment; the Docker secrets provide them as files.
AWS_ACCESS_KEY_ID="$(cat "${S3_ACCESS_KEY_ID_FILE:?S3_ACCESS_KEY_ID_FILE is required}")"
AWS_SECRET_ACCESS_KEY="$(cat "${S3_SECRET_ACCESS_KEY_FILE:?S3_SECRET_ACCESS_KEY_FILE is required}")"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
PGPASSWORD="$(cat "$POSTGRES_PASSWORD_FILE")"
export PGPASSWORD
target=/restore/gainer
# /restore itself is a tmpfs mount point and cannot be removed; only its subdirectory is reset.
rm -rf "$target"
mkdir -p "$target"
restic restore "${RESTIC_SNAPSHOT:-latest}" --target "$target" --host gainer-vps --tag gainer-vps
dump="$target/work/gainer-backup/database.dump"
keys="$target/work/gainer-backup/persistent-keys.tar.gz"
test -s "$dump"
test -s "$keys"

export PGHOST="${PGHOST:-postgres}" PGPORT="${PGPORT:-5432}" PGUSER="${PGUSER:-gainer}"
# The name was validated above, so embedding it in the query is safe.
exists="$(psql --dbname=postgres --set=ON_ERROR_STOP=1 --tuples-only --no-align \
  --command="SELECT 1 FROM pg_database WHERE datname = '$restore_database'")"
if [ "$exists" != 1 ]; then
  createdb "$restore_database"
fi

pg_restore \
  --dbname="$restore_database" \
  --clean --if-exists --no-owner --exit-on-error "$dump"

psql --dbname="$restore_database" --set=ON_ERROR_STOP=1 <<'SQL'
SELECT COUNT(*) AS identity_users FROM identity.users;
SELECT COUNT(*) AS body_goals FROM tracking.body_goals;
SELECT COUNT(*) AS workouts FROM training.workouts;
SELECT COUNT(*) AS processed_mutations FROM sync.processed_mutations;
SELECT "MigrationId" FROM identity."__EFMigrationsHistory" ORDER BY "MigrationId" DESC LIMIT 1;
SQL

echo "Restore verified in the isolated database $restore_database. Persistent keys remain staged in $keys for deliberate operator recovery."
