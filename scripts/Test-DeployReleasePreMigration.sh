#!/usr/bin/env bash
# Control-flow test for the pre-migration backup and the image cleanup in deploy/scripts/deploy-release.sh.
#
# deploy-release.sh works on fixed host paths (/srv/gainer, /etc/gainer), so each case runs it in a
# throwaway container. Stubs for docker and curl on PATH record every call; the docker stub returns
# the exit codes a case chooses for the pending-migration check, the backup and image removal, and
# lists a fixed set of image tags. No real compose command, image pull, image removal or backup runs.
#
# Usage: scripts/Test-DeployReleasePreMigration.sh (needs Docker).
set -euo pipefail

repo_root="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# Any image with bash and GNU coreutils works; this one is already pinned for the migrator.
runner_image="$(awk '/^FROM .*aspnet/ { print $2; exit }' "${repo_root}/deploy/Dockerfile.migrator")"
[[ -n "${runner_image}" ]] || { echo "TEST FAILED: no runner image found." >&2; exit 1; }

scratch="$(mktemp -d)"
trap 'rm -rf "${scratch}"' EXIT

mkdir -p "${scratch}/bin"
cat >"${scratch}/bin/docker" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>/test/calls.log
case " $* " in
    *" run --rm migrator --check-pending "*) exit "${STUB_CHECK_EXIT:-0}" ;;
    *" run --rm -e BACKUP_EXTRA_TAG=pre-migration backup "*) exit "${STUB_BACKUP_EXIT:-0}" ;;
    " image ls "*)
        for repository in api migrator edge backup; do
            for tag in sha-new sha-old sha-older; do
                printf 'ghcr.io/example/gainer-%s:%s\n' "${repository}" "${tag}"
            done
        done
        printf 'ghcr.io/example/gainer-backup:local-old\n'
        printf 'ghcr.io/example/gainer-api:<none>\n'
        printf 'ghcr.io/example/other:sha-older\n'
        exit 0
        ;;
    " image rm "*) exit "${STUB_RM_EXIT:-0}" ;;
esac
exit 0
STUB
# shellcheck disable=SC2016 # expands when the stub runs
printf '#!/bin/sh\nexit "${STUB_CURL_EXIT:-0}"\n' >"${scratch}/bin/curl"
chmod 0755 "${scratch}/bin/docker" "${scratch}/bin/curl"

failures=0
fail() {
    echo "  FAIL: $*" >&2
    failures=$((failures + 1))
}

# run_case <name> <check exit> <backup exit> <extra env line or empty>
# Optional variables: rm_exit (exit code of image rm), curl_exit (exit code of the health check).
# Sets case_exit, case_calls and case_log.
run_case() {
    local name="$1" check_exit="$2" backup_exit="$3" extra_env="$4"
    local work="${scratch}/${name}"
    mkdir -p "${work}"
    : >"${work}/calls.log"
    echo "==> ${name}"
    case_exit=0
    docker run --rm --user 0 \
        --env STUB_CHECK_EXIT="${check_exit}" \
        --env STUB_BACKUP_EXIT="${backup_exit}" \
        --env STUB_RM_EXIT="${rm_exit:-0}" \
        --env STUB_CURL_EXIT="${curl_exit:-0}" \
        --env EXTRA_ENV="${extra_env}" \
        --env HOST_OWNER="$(id -u):$(id -g)" \
        --volume "${repo_root}/deploy/scripts/deploy-release.sh:/test/deploy-release.sh:ro" \
        --volume "${scratch}/bin:/test/bin:ro" \
        --volume "${work}:/test/out" \
        --entrypoint bash "${runner_image}" -c '
            set -eu
            mkdir -p /etc/gainer /srv/gainer/releases/old/deploy /srv/gainer/releases/new/deploy
            touch /srv/gainer/releases/old/deploy/compose.yaml /srv/gainer/releases/new/deploy/compose.yaml
            ln -s /srv/gainer/releases/old /srv/gainer/current
            printf "GAINER_SECRETS_DIR=/etc/gainer/secrets\n" >/etc/gainer/deployment.env
            if [ -n "${EXTRA_ENV}" ]; then printf "%s\n" "${EXTRA_ENV}" >>/etc/gainer/deployment.env; fi
            ln -s /test/out/calls.log /test/calls.log
            code=0
            PATH="/test/bin:${PATH}" bash /test/deploy-release.sh new ghcr.io/example >/test/out/output.log 2>&1 || code=$?
            echo "${code}" >/test/out/exit
            chown -R "${HOST_OWNER}" /test/out
        ' || fail "${name}: the test container failed."
    case_exit="$(cat "${work}/exit")"
    case_calls="$(cat "${work}/calls.log")"
    case_log="$(cat "${work}/output.log")"
}

new_compose=/srv/gainer/releases/new/deploy/compose.yaml
old_compose=/srv/gainer/releases/old/deploy/compose.yaml

backup_called() { grep -q -- '--profile operations run --rm -e BACKUP_EXTRA_TAG=pre-migration backup' <<<"${case_calls}"; }
new_up_called() { grep -q -- "--file ${new_compose} up -d --wait" <<<"${case_calls}"; }
old_up_called() { grep -q -- "--file ${old_compose} up -d --wait" <<<"${case_calls}"; }
check_before_backup_before_up() {
    local check backup up
    check="$(grep -n -- 'run --rm migrator --check-pending' <<<"${case_calls}" | cut -d: -f1)"
    backup="$(grep -n -- 'BACKUP_EXTRA_TAG=pre-migration backup' <<<"${case_calls}" | cut -d: -f1)"
    up="$(grep -n -- "--file ${new_compose} up -d --wait" <<<"${case_calls}" | cut -d: -f1)"
    [[ -n "${check}" && -n "${backup}" && -n "${up}" && "${check}" -lt "${backup}" && "${backup}" -lt "${up}" ]]
}

run_case no-pending 0 0 ""
[[ "${case_exit}" == 0 ]] || fail "no-pending: exit ${case_exit}, expected 0."
backup_called && fail "no-pending: the backup ran."
new_up_called || fail "no-pending: the new release was not started."
grep -q 'No pending migrations, skipping pre-migration backup.' <<<"${case_log}" || fail "no-pending: message missing."

# Only the exact value 1 skips the backup.
run_case pending 3 0 "GAINER_SKIP_PRE_MIGRATION_BACKUP=0"
[[ "${case_exit}" == 0 ]] || fail "pending: exit ${case_exit}, expected 0."
check_before_backup_before_up || fail "pending: expected check, then backup, then up."

run_case backup-fails 3 1 ""
[[ "${case_exit}" != 0 ]] || fail "backup-fails: the deployment succeeded."
new_up_called && fail "backup-fails: the new release was started."
old_up_called || fail "backup-fails: the previous release was not restored."

run_case skip-switch 3 0 "GAINER_SKIP_PRE_MIGRATION_BACKUP=1"
[[ "${case_exit}" == 0 ]] || fail "skip-switch: exit ${case_exit}, expected 0."
backup_called && fail "skip-switch: the backup ran."
new_up_called || fail "skip-switch: the new release was not started."
grep -q 'WARNING: Migrating WITHOUT a pre-migration backup' <<<"${case_log}" || fail "skip-switch: warning missing."

run_case check-fails 1 0 ""
[[ "${case_exit}" != 0 ]] || fail "check-fails: the deployment succeeded."
backup_called && fail "check-fails: the backup ran."
new_up_called && fail "check-fails: the new release was started."
grep -q 'Pending migration check failed with exit code 1.' <<<"${case_log}" || fail "check-fails: message missing."

removed_images() { grep '^image rm ' <<<"${case_calls}" | sed 's/^image rm //' | sort || true; }
older_removed="$(printf 'ghcr.io/example/gainer-%s:sha-older\n' api backup edge migrator)"
expected_removed="$(printf '%s\nghcr.io/example/gainer-backup:local-old\n' "${older_removed}" | sort)"

# A successful rollout removes only the tags of older releases of the Gainer repositories, never
# the current or previous tags or other repositories.
run_case cleanup 0 0 ""
[[ "${case_exit}" == 0 ]] || fail "cleanup: exit ${case_exit}, expected 0."
[[ "$(removed_images)" == "${expected_removed}" ]] || fail "cleanup: removed $(removed_images | tr '\n' ' ')"
grep -q -- 'image ls --filter reference=ghcr.io/example/gainer-\*' <<<"${case_calls}" \
    || fail "cleanup: images were not listed for the Gainer repositories only."
grep -q -- ' -f' <<<"$(grep '^image rm ' <<<"${case_calls}")" && fail "cleanup: image rm used -f."
grep -q 'Removed old image ghcr.io/example/gainer-api:sha-older.' <<<"${case_log}" || fail "cleanup: message missing."

# A tag the previous env file names (here quoted, as Compose allows) is kept for the rollback.
run_case keep-env-tag 0 0 'GAINER_BACKUP_IMAGE="ghcr.io/example/gainer-backup:local-old"'
[[ "${case_exit}" == 0 ]] || fail "keep-env-tag: exit ${case_exit}, expected 0."
[[ "$(removed_images)" == "${older_removed}" ]] || fail "keep-env-tag: removed $(removed_images | tr '\n' ' ')"

# An inline comment after the value does not hide the tag either.
run_case keep-env-tag-comment 0 0 'GAINER_BACKUP_IMAGE=ghcr.io/example/gainer-backup:local-old # previous release'
[[ "${case_exit}" == 0 ]] || fail "keep-env-tag-comment: exit ${case_exit}, expected 0."
[[ "$(removed_images)" == "${older_removed}" ]] \
    || fail "keep-env-tag-comment: removed $(removed_images | tr '\n' ' ')"

# A failing removal warns but keeps the deployment successful.
rm_exit=1 run_case cleanup-fails 0 0 ""
[[ "${case_exit}" == 0 ]] || fail "cleanup-fails: exit ${case_exit}, expected 0."
[[ "$(removed_images)" == "${expected_removed}" ]] || fail "cleanup-fails: removal not attempted for all old tags."
grep -q 'WARNING: could not remove image ghcr.io/example/gainer-edge:sha-older.' <<<"${case_log}" \
    || fail "cleanup-fails: warning missing."
grep -q 'Deployment new completed successfully.' <<<"${case_log}" || fail "cleanup-fails: success message missing."

# A failed health check rolls back and removes nothing.
curl_exit=1 run_case health-fails 0 0 ""
[[ "${case_exit}" != 0 ]] || fail "health-fails: the deployment succeeded."
old_up_called || fail "health-fails: the previous release was not restored."
grep -q '^image ' <<<"${case_calls}" && fail "health-fails: images were listed or removed."

if [[ "${failures}" -gt 0 ]]; then
    echo "Deploy release test failed (${failures} failure(s))." >&2
    exit 1
fi
echo "Deploy release test passed."
