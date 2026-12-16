#!/usr/bin/env bash
# Instala o watcher do proxy. Roda como root, com sudo, ou sem nenhum dos dois.
# Sem dependence de systemd, de "install" nem de nohup: container estranho aguenta.
set -euo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"
BIN=/usr/local/bin
VPS="$D/vps"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then SUDO="sudo"
  else echo "preciso de root (ou de sudo) para escrever em /etc e $BIN"; exit 1; fi
fi

for f in watch-proxy.sh github-proxy-loop.sh github-proxy-test github-proxy.profile; do
  [ -f "$VPS/$f" ] || { echo "faltou vps/$f"; exit 1; }
done

# copia sem depender do coreutils "install"
por() { # por <origem> <destino> <modo>
  $SUDO cp -f "$1" "$2.tmp" && $SUDO chmod "${3:-0644}" "$2.tmp" && $SUDO mv -f "$2.tmp" "$2"
}
por "$VPS/watch-proxy.sh"       "$BIN/github-proxy-watch" 0755
por "$VPS/github-proxy-loop.sh" "$BIN/github-proxy-loop"  0755
por "$VPS/github-proxy-test"    "$BIN/github-proxy-test"  0755
por "$VPS/github-proxy.profile" /etc/profile.d/github-proxy.sh 0644
touch /var/lib/github-proxy.log 2>/dev/null || LOGDIR=/tmp || true

# onde gravar o pidfile
PIDDIR=/tmp
[ -d /run ] && PIDDIR=/run
[ -w "$PIDDIR" ] || PIDDIR=/tmp
PIDF="$PIDDIR/github-proxy-loop.pid"

if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
  echo "systemd: instalando o timer de 60 s"
  por "$VPS/github-proxy.service" /etc/systemd/system/github-proxy.service 0644
  por "$VPS/github-proxy.timer"   /etc/systemd/system/github-proxy.timer   0644
  systemctl daemon-reload
  systemctl enable --now github-proxy.timer
else
  echo "sem systemd: laco em background (pid em $PIDF)"
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF" 2>/dev/null)" 2>/dev/null; then
    echo "  o laco ja roda (pid $(cat "$PIDF"))"
  else
    if command -v nohup >/dev/null 2>&1; then
      nohup "$BIN/github-proxy-loop" >/var/lib/github-proxy.loop.log 2>&1 &
    else
      "$BIN/github-proxy-loop" >/var/lib/github-proxy.loop.log 2>&1 &
    fi
    echo $! > "$PIDF"
    echo "  laco iniciado (pid $(cat "$PIDF"))"
  fi
  if command -v crontab >/dev/null 2>&1; then
    { crontab -l 2>/dev/null | grep -v github-proxy
      echo "@reboot $BIN/github-proxy-loop >/dev/null 2>&1 &"
    } | crontab -
    echo "  cron @reboot registrado"
  else
    echo "  sem crontab: o laco morre se o container reiniciar"
  fi
fi

"$BIN/github-proxy-watch" || true
echo
echo "--- /etc/github-proxy.env ---"
cat /etc/github-proxy.env 2>/dev/null || echo "(sem proxy ainda: o proximo cron do GitHub traz um)"
echo
"$BIN/github-proxy-test" || true
