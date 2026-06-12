#!/usr/bin/env bash
set -euo pipefail

umask 077

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
ENV_FILE="${ENV_FILE:-${PROJECT_DIR}/.env}"
COMPOSE_FILE="${COMPOSE_FILE:-${PROJECT_DIR}/compose.yaml}"

if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck source=/dev/null
  . "${ENV_FILE}"
  set +a
fi

RESTIC_ENV_FILE="${RESTIC_ENV_FILE:-${PROJECT_DIR}/restic.env}"
if [[ "${RESTIC_ENV_FILE}" != /* ]]; then
  RESTIC_ENV_FILE="${PROJECT_DIR}/${RESTIC_ENV_FILE}"
fi

if [[ -f "${RESTIC_ENV_FILE}" ]]; then
  set -a
  # shellcheck source=/dev/null
  . "${RESTIC_ENV_FILE}"
  set +a
fi

VAULTWARDEN_DATA_DIR="${VAULTWARDEN_DATA_DIR:-/srv/vaultwarden/vaultwarden-data}"
CADDY_CONFIG_DIR="${CADDY_CONFIG_DIR:-/srv/vaultwarden/caddy-config}"
CADDY_DATA_DIR="${CADDY_DATA_DIR:-/srv/vaultwarden/caddy-data}"
RESTIC_STAGE_DIR="${RESTIC_STAGE_DIR:-/srv/vaultwarden/restic-stage}"
RESTIC_LOCK_FILE="${RESTIC_LOCK_FILE:-/tmp/vaultwarden-restic-backup.lock}"
RESTIC_FORGET_ARGS="${RESTIC_FORGET_ARGS:---keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune}"

COMPOSE_ENV_ARGS=()
if [[ -f "${ENV_FILE}" ]]; then
  COMPOSE_ENV_ARGS=(--env-file "${ENV_FILE}")
fi

required_commands=(docker flock rsync)
for command_name in "${required_commands[@]}"; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "Required command not found: ${command_name}" >&2
    exit 1
  fi
done

mkdir -p "$(dirname -- "${RESTIC_LOCK_FILE}")"
(umask 000; : >> "${RESTIC_LOCK_FILE}")
chmod 666 "${RESTIC_LOCK_FILE}" 2>/dev/null || true
exec {LOCK_FD}<>"${RESTIC_LOCK_FILE}"

if ! flock -n "${LOCK_FD}"; then
  echo "Another backup is already running. Exiting."
  exit 0
fi

required_env=(RESTIC_REPOSITORY RESTIC_PASSWORD AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY)
for env_name in "${required_env[@]}"; do
  if [[ -z "${!env_name:-}" ]]; then
    echo "Required environment variable is empty: ${env_name}" >&2
    exit 1
  fi
done

compose() {
  docker compose "${COMPOSE_ENV_ARGS[@]}" -f "${COMPOSE_FILE}" "$@"
}

run_restic() {
  compose --profile backup run --rm --no-deps -T restic "$@"
}

sync_dir() {
  local source_dir="$1"
  local target_name="$2"
  shift 2

  if [[ ! -d "${source_dir}" ]]; then
    echo "Source directory does not exist: ${source_dir}" >&2
    exit 1
  fi

  mkdir -p "${RESTIC_STAGE_DIR}/${target_name}"
  rsync \
    --archive \
    --delete \
    --numeric-ids \
    "$@" \
    "${source_dir}/" \
    "${RESTIC_STAGE_DIR}/${target_name}/"
}

sync_data_without_db() {
  echo "Phase 1: syncing live data except Vaultwarden SQLite files"
  sync_dir "${VAULTWARDEN_DATA_DIR}" vaultwarden-data \
    --exclude '/db.sqlite3' \
    --exclude '/db.sqlite3-shm' \
    --exclude '/db.sqlite3-wal'
  sync_dir "${CADDY_CONFIG_DIR}" caddy-config
  sync_dir "${CADDY_DATA_DIR}" caddy-data
}

sync_data_with_db() {
  echo "Phase 2: syncing stopped data including Vaultwarden SQLite files"
  sync_dir "${VAULTWARDEN_DATA_DIR}" vaultwarden-data
  sync_dir "${CADDY_CONFIG_DIR}" caddy-config
  sync_dir "${CADDY_DATA_DIR}" caddy-data
}

sync_config_snapshot() {
  echo "Phase 3: syncing configuration snapshot"
  mkdir -p "${RESTIC_STAGE_DIR}/config"
  rsync \
    --archive \
    --delete \
    --exclude '.git/' \
    --exclude 'restic.env' \
    --exclude 'restic-stage/' \
    --exclude 'restic-cache/' \
    "${PROJECT_DIR}/" \
    "${RESTIC_STAGE_DIR}/config/"
}

services_stopped=0
cleanup() {
  if [[ "${services_stopped}" -eq 1 ]]; then
    echo "Starting docker compose services"
    compose up -d vaultwarden caddy
  fi
}
trap cleanup EXIT

mkdir -p "${RESTIC_STAGE_DIR}"

sync_data_without_db

echo "Stopping docker compose services"
compose stop vaultwarden caddy
services_stopped=1

sync_data_with_db
sync_config_snapshot

echo "Starting docker compose services"
compose up -d vaultwarden caddy
services_stopped=0

echo "Checking restic repository"
if ! run_restic --quiet snapshots >/dev/null 2>&1; then
  echo "Initializing restic repository"
  run_restic init
fi

backup_id="$(date -u +%Y%m%dT%H%M%SZ)"
backup_host="$(hostname -f 2>/dev/null || hostname)"

echo "Running restic backup"
run_restic backup /backup-stage \
  --host "${backup_host}" \
  --tag vaultwarden \
  --tag automated \
  --tag "${backup_id}"

if [[ -n "${RESTIC_FORGET_ARGS}" ]]; then
  echo "Applying restic retention policy: ${RESTIC_FORGET_ARGS}"
  # shellcheck disable=SC2086
  run_restic forget ${RESTIC_FORGET_ARGS}
fi

echo "Backup completed: ${backup_id}"
