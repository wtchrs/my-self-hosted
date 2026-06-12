# My Self-Hosted Docker Compose Configuration

This gist is a docker compose configuration for a self-hosted [Vaultwarden][vaultwarden].

This configuration uses [Caddy][caddy] for a reverse proxy.
`caddy` will automatically configure TLS certificates using ACME HTTP-01 challenge.

It also includes an automated [restic][restic] backup flow for S3-compatible object
storage such as AWS S3 or Cloudflare R2.

## Get started

Clone this gist and create `.env` file:

```bash
git clone https://gist.github.com/ef8fa15e6f2681d7446367e919c50026.git vw-docker-compose
cd vw-docker-compose
cp .env.example .env
```

Edit `.env`, then start Vaultwarden and Caddy.

```bash
docker compose up -d
```

All container images are pinned with explicit version tags in `.env`. To update
service container image versions, change the image tag variables in `.env`.

## Generate vaultwarden admin token using `argon2`

You can use `argon2` CLI available on most Linux distros.

```bash
echo -n "YourPassword" | argon2 "$(openssl rand -base64 32)" -e -id -k 65540 -t 3 -p 4
# Output: $argon2id$v=19$m=65540,t=3,p=4$eFJid1l2M3NESmFEeXN4bjNuSXRXOXFrMldibnkzVDZCRmkxK0IvRWl2RT0$8U3UmOzP+WFhynzYKXhVY0x7hMt44FqvPocXLl/QAKo
```

## Disable vaultwarden admin page

You can disable vaultwarden admin page by removing `ADMIN_TOKEN` environment from
the `vaultwarden` service in `compose.yaml`.

## Backup

The backup script briefly stops `vaultwarden` and `caddy` while it prepares a
consistent backup snapshot, then starts them again before uploading the snapshot
with restic.

Create `restic.env` from the example and fill in the object storage credentials.

```bash
cp restic.env.example restic.env
chmod 600 restic.env
```

Initialize and test the backup manually:

```bash
./scripts/vaultwarden-restic-backup.sh
```

The script automatically runs `restic init` when the repository is not initialized.
Restic encrypts repository contents before uploading them to the object storage
backend. Keep `RESTIC_PASSWORD` outside this Vaultwarden instance; without it
the backup cannot be restored.

### AWS S3 repository example

```env
RESTIC_REPOSITORY=s3:s3.amazonaws.com/my-vaultwarden-backups/prod
AWS_ACCESS_KEY_ID=AKIA...
AWS_SECRET_ACCESS_KEY=...
AWS_DEFAULT_REGION=ap-northeast-2
RESTIC_PASSWORD=change-me-to-a-long-random-secret
```

### Cloudflare R2 repository example

```env
RESTIC_REPOSITORY=s3:https://<account-id>.r2.cloudflarestorage.com/my-vaultwarden-backups/prod
AWS_ACCESS_KEY_ID=...
AWS_SECRET_ACCESS_KEY=...
AWS_DEFAULT_REGION=auto
RESTIC_PASSWORD=change-me-to-a-long-random-secret
```

### Scheduled backup

Install the systemd timer and service:

```bash
sudo ./scripts/install-backup-systemd.sh
```

The installer writes `vaultwarden-restic-backup.service` and
`vaultwarden-restic-backup.timer` to `/etc/systemd/system`, using absolute paths
computed from the location of this repository. The included timer runs daily.

Uninstall the systemd timer and service:

```bash
sudo ./scripts/uninstall-backup-systemd.sh
```

Check recent timer and backup logs:

```bash
systemctl list-timers vaultwarden-restic-backup.timer
journalctl -u vaultwarden-restic-backup.service -n 100
```

## See Also

- [dani-garcia/vaultwarden wiki - Using Docker Compose](https://github.com/dani-garcia/vaultwarden/wiki/Using-Docker-Compose)
- [dani-garcia/vaultwarden wiki - Enabling admin page](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page)
- [restic documentation](https://restic.readthedocs.io/)

[vaultwarden]: https://github.com/dani-garcia/vaultwarden
[caddy]: https://caddyserver.com/
[restic]: https://restic.net/
