# Vaultwarden Docker Compose Configuration

This gist is a docker compose configuration for [Vaultwarden](https://github.com/dani-garcia/vaultwarden),
which is an [Bitwarden](https://bitwarden.com/) compatible server.

This configuration uses [caddy](https://caddyserver.com/) for a reverse proxy.
`caddy` will automatically configure TLS certificates using ACME HTTP-01 challenge.

## Get started

Clone this gist and create `.env` file:

```bash
git clone https://gist.github.com/ef8fa15e6f2681d7446367e919c50026.git
cd vw-docker-compose
touch .env
```

Edit `.env` file like the following:

```env
# .env example
VAULTWARDEN_DOMAIN="https://vaultwarden.example.com"
VAULTWARDEN_EMAIL="admin@example.com"
VAULTWARDEN_SIGNUPS_ALLOWED="true" # Change this to false after you sign up and restart `vaultwarden`.
```

After editing the `compose.yaml` file, you are ready to run `Vaultwarden`.

```bash
docker compose up -d
```

## See Also

[dani-garcia/vaultwarden Wiki - Using Docker Compose](https://github.com/dani-garcia/vaultwarden/wiki/Using-Docker-Compose)
