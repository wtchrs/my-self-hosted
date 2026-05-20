# My Self-Hosted Docker Compose Configuration

This gist is a docker compose configuration for a self-hosted [Vaultwarden][vaultwarden].

This configuration uses [Caddy][caddy] for a reverse proxy.
`caddy` will automatically configure TLS certificates using ACME HTTP-01 challenge.

## Get started

Clone this gist and create `.env` file:

```bash
git clone https://gist.github.com/ef8fa15e6f2681d7446367e919c50026.git vw-docker-compose
cd vw-docker-compose
touch .env
```

Edit `.env` file like the following:

```env
# .env example

# Caddy
ACME_CHALLENGE_EMAIL="admin@example.com"

# Vaultwarden
VAULTWARDEN_DOMAIN="vaultwarden.example.com"
VAULTWARDEN_SIGNUPS_ALLOWED="true" # Change this to false after you sign up and restart vaultwarden.
VAULTWARDEN_ADMIN_TOKEN='<PHC string format>' # It must be surrounded by single quotation marks.
```

After editing the `.env` file, you are ready to run `Vaultwarden`.

```bash
docker compose up -d
```

## Generate vaultwarden admin token using `argon2`

You can use `argon2` CLI available on most Linux Distro's.

```Bash
echo -n "YourPassword" | argon2 "$(openssl rand -base64 32)" -e -id -k 65540 -t 3 -p 4
# Output: $argon2id$v=19$m=65540,t=3,p=4$eFJid1l2M3NESmFEeXN4bjNuSXRXOXFrMldibnkzVDZCRmkxK0IvRWl2RT0$8U3UmOzP+WFhynzYKXhVY0x7hMt44FqvPocXLl/QAKo
```

## Disable vaultwarden admin page

You can disable vaultwarden admin page by removing `ADMIN_TOKEN` environment from vaultwarden service in `compose.yaml`

## See Also

- [dani-garcia/vaultwarden wiki - Using Docker Compose](https://github.com/dani-garcia/vaultwarden/wiki/Using-Docker-Compose)
- [dani-garcia/vaultwarden wiki - Enabling admin page](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page)


[vaultwarden]: https://github.com/dani-garcia/vaultwarden
[caddy]: https://caddyserver.com/
