#!/bin/bash
# Compila en VHDL-93 (como Vivado) un modulo, los bloques que usa y su testbench,
# y lo simula con nvc.
#   Uso:      bash sim/run.sh <modulo>        (ej.: bash sim/run.sh carretera)
#   Ondas:    bash sim/run.sh <modulo> --ondas  (deja sim/build/<modulo>_tb.fst para GTKWave)
set -e
cd "$(dirname "$0")/.."

m="$1"
if [ -z "$m" ]; then
  echo "Uso: bash sim/run.sh <modulo>   (synchrnzr, entradas, temporizador, ...)"
  exit 1
fi
if ! command -v nvc >/dev/null; then
  echo "No esta nvc. Instalalo con: brew install nvc  (o prueba en EDA Playground)"
  exit 1
fi

# Bloques que necesita cada modulo, en orden
case "$m" in
  entradas) deps="synchrnzr debouncer edgedtctr" ;;
  pantalla) deps="decoder" ;;
  teclado)  deps="synchrnzr" ;;
  top)      deps="synchrnzr debouncer edgedtctr decoder entradas teclado temporizador marcador pantalla lfsr carretera coche fsm_juego" ;;
  *)        deps="" ;;
esac

files=""
for d in $deps; do files="$files ../../src/$d.vhd"; done

mkdir -p sim/build
cd sim/build
rm -rf work
nvc --std=1993 -a $files "../../src/$m.vhd" "../${m}_tb.vhd"
if [ "$2" = "--ondas" ]; then
  nvc --std=1993 -e "${m}_tb" -r --wave="${m}_tb.fst"
else
  nvc --std=1993 -e "${m}_tb" -r
fi
