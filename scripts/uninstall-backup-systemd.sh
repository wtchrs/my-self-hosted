#!/usr/bin/env bash
set -euo pipefail

SERVICE_NAME="vaultwarden-restic-backup.service"
TIMER_NAME="vaultwarden-restic-backup.timer"
SYSTEMD_DIR="${SYSTEMD_DIR:-/etc/systemd/system}"

if [[ "${SYSTEMD_DIR}" == "/etc/systemd/system" && "${EUID}" -ne 0 ]]; then
  echo "This uninstaller must be run as root. Try: sudo $0" >&2
  exit 1
fi

if [[ "${SYSTEMD_DIR}" == "/etc/systemd/system" ]] && command -v systemctl >/dev/null 2>&1; then
  systemctl disable --now "${TIMER_NAME}" || true
  systemctl stop "${SERVICE_NAME}" || true
fi

removed=0
for unit_name in "${SERVICE_NAME}" "${TIMER_NAME}"; do
  unit_path="${SYSTEMD_DIR}/${unit_name}"
  if [[ -e "${unit_path}" ]]; then
    rm -f -- "${unit_path}"
    echo "Removed ${unit_path}"
    removed=1
  else
    echo "Not installed: ${unit_path}"
  fi
done

if [[ "${SYSTEMD_DIR}" == "/etc/systemd/system" ]] && command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload
  systemctl reset-failed "${SERVICE_NAME}" "${TIMER_NAME}" || true
fi

if [[ "${removed}" -eq 0 ]]; then
  echo "No Vaultwarden restic backup systemd units were removed."
fi
