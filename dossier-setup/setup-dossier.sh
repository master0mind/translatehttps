#!/usr/bin/env bash
# Sets up Dossier (https://github.com/AienTech/dossier) on a Debian or Ubuntu
# server, following the "Self-hosting" steps in its README:
#
#   1. installs Docker and the Compose plugin, if missing
#   2. fetches compose.production.yml as compose.yml
#   3. writes .env with POSTGRES_PASSWORD, DOSSIER_SECRET and DOSSIER_PASSWORD
#      (a hash of the password you type; the password itself is never stored)
#   4. optionally sets up Caddy for HTTPS, or opens port 3000 on the LAN
#   5. optionally runs Ollama with a local model
#   6. starts Dossier and waits until /api/health answers
#
# Usage:
#   curl -fsSLO <raw url of this file> && bash setup-dossier.sh
#
# Settings can be given up front instead of being asked for:
#   DOSSIER_DIR=~/dossier        where compose.yml and .env go
#   DOSSIER_DOMAIN=dossier.example.com   set up Caddy for this domain
#   DOSSIER_LAN=yes              no domain: listen on 0.0.0.0:3000 instead
#   DOSSIER_OLLAMA_MODEL=qwen2.5:7b      run Ollama with this model ("" = no)
#   DOSSIER_TELEMETRY=off        stop the daily usage ping
#
# Running it again is safe: an existing .env keeps its secrets, and only
# missing values are added.

set -euo pipefail

IMAGE="ghcr.io/aientech/dossier:latest"
COMPOSE_URL="https://raw.githubusercontent.com/AienTech/dossier/main/compose.production.yml"
DOSSIER_DIR="${DOSSIER_DIR:-$HOME/dossier}"

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# Asks a yes/no question; $2 is the default (y or n).
ask_yn() {
  local answer
  read -r -p "$1 [$( [ "$2" = y ] && echo Y/n || echo y/N )] " answer </dev/tty || true
  answer="${answer:-$2}"
  [[ "$answer" =~ ^[Yy] ]]
}

# Sets KEY=VALUE in .env, unless KEY is already set there.
env_add() {
  grep -q "^$1=" .env 2>/dev/null || printf '%s=%s\n' "$1" "$2" >> .env
}

# Sets KEY=VALUE in .env, replacing any existing value.
env_set() {
  if grep -q "^$1=" .env 2>/dev/null; then
    local tmp; tmp="$(mktemp)"
    grep -v "^$1=" .env > "$tmp"; cat "$tmp" > .env; rm -f "$tmp"
  fi
  printf '%s=%s\n' "$1" "$2" >> .env
}

command -v sudo >/dev/null || [ "$(id -u)" -eq 0 ] || die "needs root or sudo."
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

# --- 1. Docker ---------------------------------------------------------------

if ! command -v docker >/dev/null; then
  say "Installing Docker"
  curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
  $SUDO sh /tmp/get-docker.sh
  rm -f /tmp/get-docker.sh
  if [ -n "$SUDO" ]; then
    $SUDO usermod -aG docker "$USER"
    warn "added $USER to the docker group; log out and back in to run docker without sudo."
  fi
fi

# The group change only applies to new logins, so fall back to sudo for now.
DOCKER="docker"
docker info >/dev/null 2>&1 || DOCKER="$SUDO docker"
$DOCKER compose version >/dev/null 2>&1 || die "the Docker Compose plugin is missing (apt install docker-compose-plugin)."

# The published image is built for x86_64 only.
case "$(uname -m)" in
  x86_64|amd64) ;;
  *)
    warn "this server is $(uname -m); Dossier's image is x86_64 only and will run under emulation (slow, needs qemu binfmt)."
    export DOCKER_DEFAULT_PLATFORM=linux/amd64
    ;;
esac

# --- 2. Compose file -----------------------------------------------------------

say "Setting up $DOSSIER_DIR"
mkdir -p "$DOSSIER_DIR"
cd "$DOSSIER_DIR"
if [ -f compose.yml ]; then
  say "Keeping the existing compose.yml"
else
  curl -fsSL -o compose.yml "$COMPOSE_URL"
fi

# --- 3. Secrets ----------------------------------------------------------------

touch .env
chmod 600 .env

env_add POSTGRES_PASSWORD "$(openssl rand -hex 24)"
env_add DOSSIER_SECRET "$(openssl rand -base64 32)"

if grep -q '^DOSSIER_PASSWORD=argon2id:' .env; then
  say "Keeping the existing sign-in password"
else
  say "Choose the password you'll sign in to Dossier with"
  while :; do
    read -r -s -p "Password: " pw1 </dev/tty; echo
    read -r -s -p "Same again: " pw2 </dev/tty; echo
    [ -n "$pw1" ] && [ "$pw1" = "$pw2" ] && break
    warn "empty, or the passwords don't match; try again."
  done
  say "Hashing it (pulls the Dossier image the first time)"
  # hash-password reads the first line of stdin when it isn't a terminal.
  hash="$(printf '%s\n' "$pw1" | $DOCKER run --rm -i "$IMAGE" hash-password)"
  unset pw1 pw2
  [[ "$hash" == argon2id:* ]] || die "hash-password didn't print a hash."
  env_set DOSSIER_PASSWORD "$hash"
fi

# Time zone for nightly backups (03:00) and dates in documents.
if ! grep -q '^TZ=' .env; then
  tz="$(timedatectl show -p Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null || echo UTC)"
  env_add TZ "${tz:-UTC}"
fi

if [ -n "${DOSSIER_TELEMETRY:-}" ]; then
  env_set DOSSIER_TELEMETRY "$DOSSIER_TELEMETRY"
elif ! grep -q '^DOSSIER_TELEMETRY=' .env && ask_yn "Turn off the daily usage ping (random install ID + version)?" n; then
  env_add DOSSIER_TELEMETRY off
fi

# --- 4. Reaching it --------------------------------------------------------------

if [ -z "${DOSSIER_DOMAIN:-}" ] && [ -z "${DOSSIER_LAN:-}" ]; then
  read -r -p "Domain for HTTPS (e.g. dossier.example.com; empty for none): " DOSSIER_DOMAIN </dev/tty || true
fi

if [ -n "${DOSSIER_DOMAIN:-}" ]; then
  say "Setting up Caddy for https://$DOSSIER_DOMAIN"
  command -v caddy >/dev/null || { $SUDO apt-get update -qq && $SUDO apt-get install -y caddy; }
  port="$(grep '^DOSSIER_PORT=' .env | cut -d= -f2)"
  # This replaces the whole Caddyfile, as the README does; keep the old one.
  if [ -f /etc/caddy/Caddyfile ] && ! grep -q "reverse_proxy localhost:${port:-3000}" /etc/caddy/Caddyfile; then
    backup="/etc/caddy/Caddyfile.bak.$(date +%s)"
    $SUDO cp /etc/caddy/Caddyfile "$backup"
    warn "replaced /etc/caddy/Caddyfile; the old one is $backup (merge any other sites back in)."
  fi
  printf '%s {\n    reverse_proxy localhost:%s\n}\n' "$DOSSIER_DOMAIN" "${port:-3000}" | $SUDO tee /etc/caddy/Caddyfile >/dev/null
  $SUDO systemctl reload caddy || $SUDO systemctl restart caddy
  url="https://$DOSSIER_DOMAIN"
elif [ "${DOSSIER_LAN:-}" = yes ] || ask_yn "No domain. Open Dossier on this network at port 3000 (plain HTTP)?" y; then
  # Listen on every interface instead of 127.0.0.1 only.
  sed -i 's|"127.0.0.1:${DOSSIER_PORT:-3000}:3000"|"${DOSSIER_PORT:-3000}:3000"|' compose.yml
  url="http://$(hostname -I 2>/dev/null | awk '{print $1}'):3000"
  warn "don't expose port 3000 to the internet; use a domain with HTTPS for that."
else
  url="http://127.0.0.1:3000 (on this server only)"
fi

# --- 5. Local model ----------------------------------------------------------------

if [ -z "${DOSSIER_OLLAMA_MODEL+set}" ]; then
  DOSSIER_OLLAMA_MODEL=""
  if ask_yn "Run a local AI model with Ollama (needs ~6 GB extra RAM)? Say no to use OpenAI/Anthropic instead." n; then
    read -r -p "Model [qwen2.5:7b, or qwen2.5:3b on a small server]: " DOSSIER_OLLAMA_MODEL </dev/tty || true
    DOSSIER_OLLAMA_MODEL="${DOSSIER_OLLAMA_MODEL:-qwen2.5:7b}"
  fi
fi

if [ -n "$DOSSIER_OLLAMA_MODEL" ]; then
  env_set COMPOSE_PROFILES ai
  env_set DOSSIER_AI_PROVIDER local
  env_set DOSSIER_AI_URL http://ollama:11434
  env_set DOSSIER_AI_MODEL "$DOSSIER_OLLAMA_MODEL"
fi

# --- 6. Start ------------------------------------------------------------------------

say "Starting Dossier"
$DOCKER compose pull
$DOCKER compose up -d

if [ -n "$DOSSIER_OLLAMA_MODEL" ]; then
  say "Pulling $DOSSIER_OLLAMA_MODEL (a few GB)"
  $DOCKER compose exec ollama ollama pull "$DOSSIER_OLLAMA_MODEL"
fi

say "Waiting for Dossier to answer (migrations run on first start)"
port="$(grep '^DOSSIER_PORT=' .env | cut -d= -f2)"
for _ in $(seq 1 60); do
  if curl -fs "http://127.0.0.1:${port:-3000}/api/health" | grep -q '"ok"'; then
    say "Dossier is up: $url"
    echo "Sign in, then pick an AI model in Settings → AI provider and press Test connection."
    echo "Logs: cd $DOSSIER_DIR && docker compose logs -f app"
    echo "Keep a copy of $DOSSIER_DIR/.env with your backups."
    exit 0
  fi
  sleep 3
done

warn "Dossier didn't answer within 3 minutes. Its log:"
$DOCKER compose logs --tail 50 app
exit 1
