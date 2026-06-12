#!/usr/bin/env bash
set -euo pipefail

SERVICE_NAME="vaultwarden-restic-backup.service"
TIMER_NAME="vaultwarden-restic-backup.timer"
SYSTEMD_DIR="${SYSTEMD_DIR:-/etc/systemd/system}"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

PROJECT_DIR="$(dirname -- "${SCRIPT_DIR}")"
BACKUP_SCRIPT="${PROJECT_DIR}/scripts/vaultwarden-restic-backup.sh"

if [[ ! -x "${BACKUP_SCRIPT}" ]]; then
  echo "Backup script is not executable: ${BACKUP_SCRIPT}" >&2
  exit 1
fi

if [[ "${SYSTEMD_DIR}" == "/etc/systemd/system" && "${EUID}" -ne 0 ]]; then
  echo "This installer must be run as root. Try: sudo $0" >&2
  exit 1
fi

install -d -m 0755 "${SYSTEMD_DIR}"

cat >"${SYSTEMD_DIR}/${SERVICE_NAME}" <<EOF
[Unit]
Description=Back up Vaultwarden to object storage with restic
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=${PROJECT_DIR}
ExecStart=${BACKUP_SCRIPT}
EOF

cat >"${SYSTEMD_DIR}/${TIMER_NAME}" <<'EOF'
[Unit]
Description=Daily Vaultwarden restic backup

[Timer]
OnCalendar=*-*-* 03:15:00
RandomizedDelaySec=30m
Persistent=true

[Install]
WantedBy=timers.target
EOF

chmod 0644 "${SYSTEMD_DIR}/${SERVICE_NAME}" "${SYSTEMD_DIR}/${TIMER_NAME}"

if [[ "${SYSTEMD_DIR}" == "/etc/systemd/system" ]] && command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload
  systemctl enable --now "${TIMER_NAME}"
fi

echo "Installed ${SYSTEMD_DIR}/${SERVICE_NAME}"
echo "Installed ${SYSTEMD_DIR}/${TIMER_NAME}"
