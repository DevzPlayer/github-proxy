#!/usr/bin/env bash
# O timer, mas sem systemd: roda o watch a cada INTERVALO segundos.
INTERVALO="${GH_PROXY_INTERVAL:-60}"
if [ "${1:-}" = "--once" ]; then
  exec /usr/local/bin/github-proxy-watch
fi
while :; do
  /usr/local/bin/github-proxy-watch
  sleep "$INTERVALO"
done
