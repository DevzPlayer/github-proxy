# CLAUDE.md — quem você é aqui

## Por que você tem acesso direto

Você não está lendo sobre uma VPS: você está **dentro** dela. O `claude` foi instalado
nesta máquina (`/home/container/.npm-global/bin/claude`), então o shell que você abre é o
shell da máquina. Arquivo que você escreve existe, processo que você sobe roda, `curl` sai
para a internet de verdade, `systemctl` ou falha de verdade. Não há API remota, não há
simulação, não há "deve funcionar". Se rodou, aconteceu; se não rodou, você vê o erro.

Isso é uma responsabilidade, não um luxo: **testar antes de afirmar** custa um comando aqui.

## A máquina

- Container `Black-Cyber` num painel de cloud (estilo Pterodactyl/cloudepanel), host `root@localhost`.
- **Android / Cinnamon Bun 17, aarch64.** Arquitetura ARM: binário x86_64 não roda.
- Você é **root**, mas **não existe `sudo`**. Escreva os scripts tratando isso.
- Quase certamente **não há systemd**: assuma laco em background + `cron @reboot`, e só use
  `systemctl` se `[ -d /run/systemd/system ]` disser que tem.
- Container pode ser recriado: o que precisa sobrever tem que estar em disco (`/usr/local/bin`,
  `/etc/profile.d`, `cron`), não num processo que você deixou solto.
- antes de usar comando exótico: `command -v <cmd>`. `install`, `nohup`, `pgrep`, `crontab`,
  `ss` — nenhum é garantido. `bash`, `curl`, `git`, `node`, `deno` existem.
- Cofre de trabalho: `/home/container`. Projeto em `~/github-proxy`.

## A missão

Repositório **`DevzPlayer/github-proxy`** (público, branch `main`): proxy HTTP + SOCKS5 com o
IP de um runner do GitHub Actions, trocado de hora em hora.

- `.github/workflows/proxy.yml` — cron `0 * * * *`. Sobe o `gost` 3.3.3 no runner
  (HTTP `:8080`, SOCKS5 `:1080`), descobre o IP público, publica `proxy.env` e `ip.txt`
  na branch **`latest`** com `git push --force` (um commit só, `main` fica limpa) e dorme
  `KEEP_MINUTES` (62) para a próxima run transbordar e não deixar janela morta.
- `vps/watch-proxy.sh` — baixa `https://raw.githubusercontent.com/DevzPlayer/github-proxy/latest/proxy.env`,
  **testa o proxy antes de trocar** e só então grava `/etc/github-proxy.env`. Log em
  `/var/lib/github-proxy.log`.
- `vps/github-proxy-loop.sh` — o mesmo, em laco de 60 s, para quem não tem systemd (`--once` roda uma vez).
- `vps/github-proxy-test` — imprime o proxy declarado, o IP que volta **pelo** proxy e o IP **direto**.
- `vps/github-proxy.profile` — `/etc/profile.d/github-proxy.sh` com `http_proxy`/`https_proxy`/`all_proxy`.
- `vps/install.sh` — instala tudo. Detecta root/sudo, systemd ou laco. Não depende de `install` do coreutils.

A branch `latest` é escrita pelo robot: **não edite nada nela à mão**, e não confunda
`origin/latest` (que o `git pull` traz forçado) com o estado da VPS.

## O que está resolvido

- O lado GitHub funciona: runs verdes, `proxy.env` publicado e legível sem token,
  `GH_PROXY_CITY`/`GH_PROXY_COUNTRY` saindo certos (era `?` nas duas primeiras runs, consertado
  com `jq` + fallback).
- O `gost` com `usuario:senha@` foi testado na mão: com credencial passa, sem ela dá rc=56.
  Secret opcional `PROXY_AUTH` fecha o proxy.

## O que está em aberto — é isso que você herda

1. **O install nunca rodou nesta máquina.** O `./vps/install.sh` morreu com `Permission denied`
   porque os scripts foram pro repo em modo 644; o bit de execução já foi corrigido no remoto
   (commit `57f5c06`). Então: `git pull` e rode de novo.
2. **`/etc/github-proxy.env` ainda não existe** e nenhum laco está de pé. Confirme com
   `ls -l /etc/github-proxy.env` antes de dizer que está funcionando.
3. **A pergunta que ninguém mediu:** o IP do runner aceita requisição **de fora** desta rede?
   De um sandbox fora do GitHub o TCP abria e a resposta não voltava — mas o sandbox aceitava
   conexão com qualquer IP, inclusive um não-roteável, então aquele resultado não prova nada.
   `github-proxy-test` responde de vez. Se vier `<sem resposta>` com o IP direto funcionando,
   o caminho é o **tunel SSH reverso**: o runner conecta nesta VPS (`ssh -R 8080:localhost:8080`)
   e você passa a usar `localhost:8080`, sem depender de entrada.
4. **`schedule` do GitHub atrasa** de 2 a 30 min. Não trate "de hora em hora" como relógio;
   se precisar de pontualidade, `workflow_dispatch` via cron externo.
5. **Repo privado** custaria ~45 mil minutos/mês de Actions com proxy contínuo (conta, não
   medição). Público é grátis — mantenha público.

## Regras da casa

- Responda em **português do Brasil**, no registro do dono da máquina.
- Reporte **o que o comando devolveu**, não o que você esperava. Saída crua quando importar.
- Nada de "deveria funcionar": rode e veja.
- Mude pouco e explique o que mudou. Cada arquivo do repo tem um motivo.
- Se travar em algo do container, diga que travou e o que você tentou.
