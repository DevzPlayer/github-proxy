# github-proxy

Proxy **HTTP** e **SOCKS5** com o IP de um runner do **GitHub Actions**, trocado de hora em hora.
Sobe no runner, publica o IP numa branch e a sua VPS pega esse IP e aponta para ele.

```
cron GitHub (0 * * * *)  ->  runner ubuntu-latest  ->  gost (HTTP :8080 / SOCKS5 :1080)
                                    |
                                    +--> git push --force  branch "latest"  (proxy.env, ip.txt)
                                              |
                                              v
                        VPS: github-proxy.timer  (baixa a cada 60 s, testa e so entao troca)
```

## Por que assim

Runner do GitHub Actions e efêmero: o job morre em poucos minutos e o IP muda a cada execucao.
Entao o workflow **nao** morre cedo — ele sobe o proxy, publica o IP e dorme `KEEP_MINUTES`
(minuto 62 por padrao, ou seja, transborda a proxima run para nao ficar janela morta).
Do lado da VPS, o timer **testa o proxy novo antes de trocar**: se o runner novo demorar a
subir, a VPS continua no antigo em vez de quebrar.

## Uso na VPS

```bash
git clone https://github.com/DevzPlayer/github-proxy && cd github-proxy
cd github-proxy
./vps/install.sh               # root, sudo ou container sem nenhum dos dois
github-proxy-test              # mostra o proxy declarado e testa de verdade
```

O `install.sh` olha em volta: se tem systemd, instala o timer de 60 s; se nao tem
(container/Pterodactyl/Termux, caso comum), sobe um laco em background com
`github-proxy-loop.sh` e registra um `@reboot` no cron quando existe `crontab`.
Nao precisa de `sudo` se voce ja e root.

Cuidado com o teste casado: `curl -x "$GH_PROXY_HTTP" ...` com a variavel vazia
nao da erro — o curl interpreta proxy vazio como **sem proxy** e te devolve o IP
da propria VPS, como se tivesse funcionado. Por isso existe o `github-proxy-test`.

```bash
source /etc/github-proxy.env && github-proxy-test
# declarado : http://20.106.231.77:8080   ip=20.106.231.77  Amsterdam/NL
# via proxy : 20.106.231.77
# direto    : 143.20.50.201
# OK: o proxy esta de pe e o IP bate
```

Depois de instalar, `http_proxy`/`https_proxy`/`all_proxy` ja valem para `curl`, `wget`,
`git`, `pip`, `apt` em toda shell nova.

- **App fixo** (Node, PHP-FPM, Python): leia `/etc/github-proxy.env` e reaplique quando o
  mtime mudar, ou passe `http://IP:8080` na configuracao.
- **Nginx como forward**: `proxy_pass http://$IP:8080;` com `resolver 8.8.8.8 valid=60s;`.
- **Squid como cache**: `cache_peer $IP parent 8080 0 no-query default`.
- **SOCKS5** (udp incluso): `socks5h://IP:1080`.

## Arquivos

| arquivo | papel |
|---|---|
| `.github/workflows/proxy.yml` | sobe o proxy, publica o IP, fica de pe |
| `vps/watch-proxy.sh` | baixa o `proxy.env`, testa e troca |
| `vps/github-proxy.timer` / `.service` | roda o watch a cada 60 s |
| `vps/github-proxy.profile` | `/etc/profile.d` com as variaveis de proxy |
| `vps/install.sh` | instala tudo (systemd ou laco em background) |
| `vps/github-proxy-loop.sh` | o timer, quando nao ha systemd |
| `vps/github-proxy-test` | mostra e testa o proxy atual |
| `ip.txt` / `proxy.env` (branch `latest`) | IP atual, gerado pelo workflow |

## O que o workflow public

`proxy.env`, na branch `latest` (um unico commit, `main` fica limpo):

```
GH_PROXY_IP=20.14.2.9
GH_PROXY_CITY=Amsterdam
GH_PROXY_COUNTRY=NL
GH_PROXY_HTTP=http://20.14.2.9:8080
GH_PROXY_SOCKS=socks5h://20.14.2.9:1080
GH_PROXY_UPDATED_AT=2026-12-16T04:00:12Z
GH_PROXY_RUN=19876543210
```

Sem `jq` e sem token na VPS: repo publico, `raw.githubusercontent.com` resolve.

## Senha no proxy (opcional)

Crie o secret `PROXY_AUTH` com `usuario:senha` e o proxy deixa de ser aberto:

```bash
gh secret set PROXY_AUTH --body "devz:uma-senha-forte"
# ou: curl -x "http://devz:uma-senha-forte@IP:8080" https://api.ipify.org
```

## Mineralogia

- **Repo publico**: minutos de Actions sao gratis. E o caminho — `proxy.env` so carrega um IP.
- **Repo privado**: proxy continuo consome tempo de parede, ~45 mil minutos/mes
  (62 min x 24 x 30). Estoura o plano gratis. Em repo privado use `KEEP_MINUTES: 0` no
  workflow: o job dura ~2 min, o IP continua mudando de hora em hora, mas o proxy so existe
  enquanto o job roda.
- **Cron do GitHub atrasa**: `schedule` nao e relogio, atrasa de 2 a 30 min. Para pontuar,
  dispare tambem por `workflow_dispatch` (cron-job.org batendo na API funciona bem).
- **Regiao do runner varia** (Azure US/EU/Asia): o IP muda de hora em hora e o pais junto.
  `GH_PROXY_CITY`/`GH_PROXY_COUNTRY` dizem onde voce caiu.
- **Entrada no runner**: de fora, o TCP em `:8080`/`:1080` abre, mas o pedido
  nao voltou resposta no teste que eu fiz daqui. Pode ser a minha rede, pode ser
  o caminho de volta do runner. O `github-proxy-test` na sua VPS decide: se la
  tambem vier `<sem resposta>`, ative o tunel reverso abaixo.
- **Rode na mao**: aba Actions > proxy rotativo > Run workflow, com `keep_minutes` na mao.

## Plano B se a entrada no runner estiver bloqueada

Tunel SSH reverso: o runner conecta na VPS e abre uma porta la.

```bash
# dentro do workflow, depois de subir o gost:
ssh -p "$VPS_PORT" -o StrictHostKeyChecking=no -R 8080:localhost:8080 "$VPS_USER@$VPS_HOST" -N &
```

Aí a VPS usa `localhost:8080` e nem precisa do IP.
