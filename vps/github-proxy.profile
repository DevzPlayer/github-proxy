# carrega o proxy atual do GitHub Actions em toda shell nova
[ -f /etc/github-proxy.env ] && . /etc/github-proxy.env
export http_proxy="${GH_PROXY_HTTP:-}" https_proxy="${GH_PROXY_HTTP:-}"
export HTTP_PROXY="$http_proxy" HTTPS_PROXY="$https_proxy"
export all_proxy="${GH_PROXY_SOCKS:-}"
export no_proxy="localhost,127.0.0.1,::1,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16"
