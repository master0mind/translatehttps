# Dossier setup

Helpers for self-hosting [Dossier](https://github.com/AienTech/dossier), a single-user job-search app (Next.js + PostgreSQL 18, run with Docker Compose).

- `setup-dossier.sh`: takes a fresh Debian/Ubuntu server to a running Dossier. It installs Docker, fetches the production `compose.yml`, writes `.env` with generated secrets and your hashed sign-in password, optionally sets up Caddy (HTTPS) or LAN access and Ollama, then starts it and waits for `/api/health`.
- `env.template`: every `.env` setting, for doing it by hand or tweaking later.

## Run it

On the server (2 vCPUs / 2 GB RAM minimum, x86_64; point your domain's DNS `A` record at it first if you want HTTPS):

```bash
curl -fsSLO https://raw.githubusercontent.com/master0mind/translatehttps/ccr-bdaa7b17-ggp5xu/dossier-setup/setup-dossier.sh
bash setup-dossier.sh
```

It asks for a sign-in password, a domain (or LAN access), whether to turn off the usage ping and whether to run a local model. To skip the questions:

```bash
DOSSIER_DOMAIN=dossier.example.com DOSSIER_OLLAMA_MODEL= DOSSIER_TELEMETRY=off bash setup-dossier.sh
```

Running it again is safe: existing secrets in `~/dossier/.env` are kept.

Afterwards, sign in and pick an AI provider in **Settings → AI provider** (unless you chose Ollama, which is preconfigured).

## Day to day

```bash
cd ~/dossier
docker compose logs -f app                       # logs
docker compose pull && docker compose up -d      # upgrade (back up first)
docker compose exec -T db pg_dump -U dossier -Fc dossier > dossier.dump   # DB backup
docker compose cp app:/data/backups ./backups    # copy nightly exports off
```

Keep a copy of `.env` with your backups: saved API keys can't be decrypted without its `DOSSIER_SECRET`.
