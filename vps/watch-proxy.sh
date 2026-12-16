#!/usr/bin/env bash
# Baixa o IP novo do runner do GitHub Actions, testa ANTES de trocar
# e so entao atualiza /etc/github-proxy.env
set -uo pipefail

REPO="${GH_PROXY_REPO:-DevzPlayer/github-proxy}"
BRANCH="${GH_PROXY_BRANCH:-latest}"
URL="https://raw.githubusercontent.com/${REPO}/${BRANCH}/proxy.env"
ENV_FILE="/etc/github-proxy.env"
LOG="/var/lib/github-proxy.log"

log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*" >> "$LOG"; }

TMP="$(mktemp)"
curl -fsS --max-time 15 "$URL" -o "$TMP" || { log "download falhou ($URL)"; rm -f "$TMP"; exit 0; }
# shellcheck disable=SC1090
. "$TMP"

[ -n "${GH_PROXY_IP:-}" ] || { log "proxy.env sem GH_PROXY_IP"; exit 0; }

TESTE="$(curl -fsS --max-time 20 -x "${GH_PROXY_HTTP}" https://api.ipify.org 2>/dev/null)"
if [ "$TESTE" != "$GH_PROXY_IP" ]; then
  log "proxy ${GH_PROXY_IP} mudo (retorno='${TESTE}') - mantendo o atual"
  exit 0
fi

if [ -f "$ENV_FILE" ] && grep -q "^GH_PROXY_IP=${GH_PROXY_IP}$" "$ENV_FILE"; then
  exit 0
fi

install -m 0644 "$TMP" "$ENV_FILE"
log "proxy trocado para ${GH_PROXY_IP} (${GH_PROXY_CITY:-?}/${GH_PROXY_COUNTRY:-?})"
rm -f "$TMP"
