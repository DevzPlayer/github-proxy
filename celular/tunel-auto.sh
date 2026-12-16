#!/data/data/com.termux/files/usr/bin/bash
# tunel-auto.sh — o mesmo tunel, mas que se levanta sozinho e refaz quando cai.
#
# ONDE ISSO RODA: no celular, no Termux. Nao e no container.
#
# PRE-REQUISITOS (uma vez so):
#   pkg install termux-services chisel   (ou o chisel que voce ja usa)
#   app Termux:Boot na loja (F-Droid)  ->  permite script em ~/.termux/boot/
#   Android: Termux -> Bateria -> "Sem otimizacao" (senao o sistema mata o processo)
#
# INSTALAR:
#   mkdir -p ~/.termux/boot
#   cp tunel-auto.sh ~/.termux/boot/ && chmod +x ~/.termux/boot/tunel-auto.sh
#   tuning no proximo boot (ou rode agora na mao para testar)

CHISEL_SERVER="${CHISEL_SERVER:-https://sua-vps:2109}"   # <- o seu de sempre
ALAVANCA="${ALAVANCA:-R:1080:localhost:1080}"            # <- porta local do proxy
INTERVALO=5
LOG="$HOME/tunel.log"

mkdir -p "$HOME/.termux"
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock   # segura a CPU acordada
command -v termux-wake-unlock >/dev/null 2>&1

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }

log "subindo o tunel (server=$CHISEL_SERVER alavanca=$ALAVANCA)"
while :; do
  # --ping: se o server parar de responder, o chisel sai e o laco reabre
  chisel client --ping 20s "$CHISEL_SERVER" "$ALAVANCA" >> "$LOG" 2>&1
  cod=$?
  log "chisel saiu (codigo $cod) — reabrindo em ${INTERVALO}s"
  sleep "$INTERVALO"
done
