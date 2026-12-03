#!/bin/bash
# roda.sh <app> <pasta>: cada jeito numa rodada, com foto a cada 2 s e o registro do app
APP="$1"; SAI="$2"; mkdir -p "$SAI"
DT=$(xcrun simctl list devicetypes | grep -F "$TIPO (" | grep -o 'com.apple.CoreSimulator.SimDeviceType[^)]*' | head -1)
RT=$(xcrun simctl list runtimes | grep -o "com.apple.CoreSimulator.SimRuntime.iOS-26-[0-9-]*" | sort -V | tail -1)
UDID=$(xcrun simctl create ab "$DT" "$RT")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" "$APP"
roda() {  # nome, segundos, argumentos
  NOME="$1"; TEMPO="$2"; shift 2
  echo "== $NOME: $*"
  xcrun simctl spawn "$UDID" log stream --style compact --predicate 'process == "AnuncioAB" AND eventMessage CONTAINS "[ab]"' > "$SAI/$NOME.txt" 2>&1 &
  L=$!
  sleep 2
  xcrun simctl launch "$UDID" com.teste.anuncioab "$@" > /dev/null
  FIM=$(($(date +%s) + TEMPO)); N=0
  while [ $(date +%s) -lt $FIM ]; do
    H=$(date +%H%M%S); xcrun simctl io "$UDID" screenshot --type=jpeg "$SAI/${NOME}_$H.jpg" > /dev/null 2>&1
    sips -Z 500 "$SAI/${NOME}_$H.jpg" > /dev/null 2>&1
    grep -q "FIM" "$SAI/$NOME.txt" && break
    sleep 2
  done
  xcrun simctl terminate "$UDID" com.teste.anuncioab 2> /dev/null
  kill $L
}
if [ "$RODADAS" = "trava" ]; then
  # Trava do intersticial do Cherry: ninguem fecha o anuncio; a trava derruba aos 8 s e o seguinte tem de abrir
  roda trava_video 150 vezes=4 vigia=8 id=ca-app-pub-3940256099942544/5135589807
  roda trava_imagem 110 vezes=3 vigia=8
  roda trava_retrato 110 vezes=3 vigia=8 giro=retrato
  xcrun simctl shutdown "$UDID"
  exit 0
fi
roda uikit 260 vezes=8
roda laco 260 vezes=8 laco=sim
roda retrato 200 vezes=6 giro=retrato
roda somgoogle 200 vezes=6 som=google
roda video 150 vezes=4 id=ca-app-pub-3940256099942544/5135589807
xcrun simctl shutdown "$UDID"
