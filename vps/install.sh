#!/usr/bin/env bash
# Instala o watcher do proxy. Roda como root, com sudo, ou sem nenhum dos dois.
set -euo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then SUDO="sudo"
  else echo "preciso de root (ou de sudo) para escrever em /etc e /usr/local"; exit 1; fi
fi

for f in watch-proxy.sh github-proxy-loop.sh github-proxy-test; do
  [ -f "$D/vps/$f" ] || { echo "faltou vps/$f"; exit 1; }
done

$SUDO install -m 0755 "$D/vps/watch-proxy.sh"       /usr/local/bin/github-proxy-watch
$SUDO install -m 0755 "$D/vps/github-proxy-loop.sh" /usr/local/bin/github-proxy-loop
$SUDO install -m 0755 "$D/vps/github-proxy-test"    /usr/local/bin/github-proxy-test
$SUDO install -m 0644 "$D/vps/github-proxy.profile" /etc/profile.d/github-proxy.sh
touch /var/lib/github-proxy.log

if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
  echo "systemd: instalado o timer de 60 s"
  $SUDO install -m 0644 "$D/vps/github-proxy.service" /etc/systemd/system/github-proxy.service
  $SUDO install -m 0644 "$D/vps/github-proxy.timer"   /etc/systemd/system/github-proxy.timer
  systemctl daemon-reload
  systemctl enable --now github-proxy.timer
else
  echo "sem systemd (container?): laco em background + cron no boot"
  PIDF=/run/github-proxy-loop.pid
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    echo "  o laco ja roda (pid $(cat "$PIDF"))"
  else
    nohup /usr/local/bin/github-proxy-loop >/var/lib/github-proxy.loop.log 2>&1 &
    echo $! > "$PIDF"
    echo "  laco iniciado (pid $(cat "$PIDF"))"
  fi
  if command -v crontab >/dev/null 2>&1; then
    { crontab -l 2>/dev/null | grep -v github-proxy
      echo '@reboot /usr/local/bin/github-proxy-loop >/dev/null 2>&1 &'
      echo '*/10 * * * * [ -f /run/github-proxy-loop.pid ] && kill -0 "$(cat /run/github-proxy-loop.pid)" 2>/dev/null || /usr/local/bin/github-proxy-loop >/dev/null 2>&1 &'
    } | crontab -
    echo "  cron registrado"
  fi
fi

/usr/local/bin/github-proxy-watch || true
echo
echo "--- /etc/github-proxy.env ---"
cat /etc/github-proxy.env 2>/dev/null || echo "(sem proxy ainda: o proximo cron do GitHub traz um)"
echo
/usr/local/bin/github-proxy-test || true
