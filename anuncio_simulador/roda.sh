#!/bin/bash
# Abre o app no simulador de iPhone, deixa o AUTOTESTE do jogo abrir o video e o intersticial e
# toca no X do anuncio (procura o botao pela arvore de acessibilidade com o AXe).
# Entradas: BUNDLE, SEGUNDOS. Saida: fotos/ (jpg + console.log + sistema.log + arvores ui_*.json)
set -x
mkdir -p fotos
APP=$(ls -d dd/Build/Products/*-iphonesimulator/*.app | head -1)
RT=$(xcrun simctl list runtimes | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-[0-9-]*' | sort -V | tail -1)
DT=$(xcrun simctl list devicetypes | grep -F "iPhone 16 Pro (" | grep -o 'com.apple.CoreSimulator.SimDeviceType[^)]*' | head -1)
UDID=$(xcrun simctl create teste "$DT" "$RT")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" "$APP"
PROC=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APP/Info.plist")
xcrun simctl spawn "$UDID" log stream --style compact --predicate "process == \"$PROC\"" > fotos/sistema.log 2>&1 &
LOGPID=$!
set +x
( xcrun simctl launch --console-pty "$UDID" "$BUNDLE" > fotos/console.log 2>&1 & )

# Toca no centro do 1o elemento cujo rotulo parece "fechar"/"pular"/"nao rastrear". Devolve 0 se tocou.
toca_fechar() {
  axe describe-ui --udid "$UDID" > "fotos/ui_$1.json" 2>/dev/null || return 1
  XY=$(python3 - "fotos/ui_$1.json" <<'PY'
import json, sys, re
try: arv = json.load(open(sys.argv[1]))
except Exception: sys.exit(1)
bons = re.compile(r"(close|fechar|skip|pular|ask app not to track|n.o rastrear|dismiss|done|concluir|×|^x$)", re.I)
achados = []
def anda(n):
    if isinstance(n, list):
        for f in n: anda(f)
        return
    if not isinstance(n, dict): return
    rot = " ".join(str(n.get(k) or "") for k in ("AXLabel", "AXUniqueId", "title", "AXValue")).strip()
    fr = n.get("frame") or {}
    if rot and bons.search(rot) and fr.get("width", 0) > 0:
        achados.append((rot, fr))
    for k in ("children", "AXChildren"):
        if k in n: anda(n[k])
anda(arv)
if not achados: sys.exit(1)
rot, fr = achados[0]
print("%d %d %s" % (fr["x"] + fr["width"] / 2, fr["y"] + fr["height"] / 2, rot.replace(" ", "_")))
PY
) || return 1
  set -- $XY
  echo "$(date +%T) tocando '$3' em $1,$2" | tee -a fotos/toques.log
  axe tap -x "$1" -y "$2" --udid "$UDID" >> fotos/toques.log 2>&1
}

T0=$(date +%s); N=0
while [ $(( $(date +%s) - T0 )) -lt "$SEGUNDOS" ]; do
  N=$((N+1)); H=$(printf %04d $(( $(date +%s) - T0 )))
  xcrun simctl io "$UDID" screenshot --type=jpeg "fotos/${H}s.jpg" > /dev/null 2>&1 && sips -Z 700 "fotos/${H}s.jpg" > /dev/null 2>&1
  C=$(grep -h "\[autoteste\]" fotos/console.log fotos/sistema.log 2>/dev/null)
  echo "$C" | grep -q "FIM" && { echo "autoteste terminou"; break; }
  ULT=$(echo "$C" | grep -oE "ABRINDO_VIDEO|DEPOIS_DO_VIDEO|ABRINDO_INTERSTICIAL|DEPOIS_DO_INTERSTICIAL" | tail -1)
  # com anuncio aberto: espera o video acabar (~35 s) e procura o X a cada volta
  if [ "$ULT" = "ABRINDO_VIDEO" ] || [ "$ULT" = "ABRINDO_INTERSTICIAL" ]; then
    [ -z "$DESDE" ] && DESDE=$(date +%s)
    ABERTO=$(( $(date +%s) - DESDE ))
    if [ $ABERTO -ge 33 ] && ! toca_fechar "$H" && [ $ABERTO -ge 60 ] && [ $((N % 4)) -eq 0 ]; then
      # nenhum rotulo achado: toca nos cantos de cima (onde fica o X), em pe e deitado
      for P in "380 60" "840 30" "30 30"; do
        echo "$(date +%T) canto $P" >> fotos/toques.log; axe tap -x ${P% *} -y ${P#* } --udid "$UDID" >> fotos/toques.log 2>&1
      done
    fi
  else
    DESDE=""
    # antes dos anuncios: janela de rastreamento da Apple, se aparecer
    [ $(( $(date +%s) - T0 )) -lt 120 ] && [ $((N % 3)) -eq 0 ] && toca_fechar "$H"
  fi
  sleep 3
done
grep -h "\[autoteste\]\|Yodo1\|callback result" fotos/console.log | tail -80
kill $LOGPID 2>/dev/null
xcrun simctl shutdown "$UDID" || true
ls fotos | wc -l
