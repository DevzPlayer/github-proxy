#!/usr/bin/env bash
set -euo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"

install -m 0755 "$D/vps/watch-proxy.sh"      /usr/local/bin/github-proxy-watch
install -m 0644 "$D/vps/github-proxy.service" /etc/systemd/system/github-proxy.service
install -m 0644 "$D/vps/github-proxy.timer"   /etc/systemd/system/github-proxy.timer
install -m 0644 "$D/vps/github-proxy.profile" /etc/profile.d/github-proxy.sh
touch /var/lib/github-proxy.log

systemctl daemon-reload
systemctl enable --now github-proxy.timer

github-proxy-watch || true
echo
echo "--- /etc/github-proxy.env ---"
cat /etc/github-proxy.env 2>/dev/null || echo "(sem proxy ainda: rode a workflow ou espere o proximo cron)"
echo
echo "Logue de novo (ou 'source /etc/profile.d/github-proxy.sh') e teste:"
echo "  curl -x \"\$GH_PROXY_HTTP\" https://api.ipify.org"
