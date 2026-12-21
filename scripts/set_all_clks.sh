#!/bin/bash
# set_all_clks.sh — Pone el PHC de todos los bridges a la hora del PC de instrumentación,
# a la vez y con la menor diferencia posible entre ellos.
#
# Uso:      ./set_all_clks.sh              (bridges y PHC por defecto)
#           PHC=/dev/ptp1 ./set_all_clks.sh br90 br62
#
# Ejecutar en el PC de instrumentación. Requisitos en cada bridge:
#   - acceso por ssh con clave (sin contraseña) usando el nombre brXX;
#   - sudo sin contraseña para phc_ctl (ssh sin terminal no puede pedirla).
# Con gPTP en marcha en los bridges, el servo volverá a mover el PHC después: para
# partir de la misma hora, ejecutar con gPTP parado.
#
# Versión base del estudiante (un bridge):
#   now=$(date +%s.%N)
#   ssh <bridge> "sudo phc_ctl /dev/ptp0 set $now"

set -u

BRIDGES=("$@")
[ ${#BRIDGES[@]} -eq 0 ] && BRIDGES=(br90 br62 br91 br67 br92 br68)
PHC=${PHC:-/dev/ptp0}

# Conexión ssh compartida (ControlMaster): el coste del handshake (cientos de ms y
# variable) se paga una vez en la fase 1 y no entre el "date" y el "set".
SOCKDIR=$(mktemp -d)
SSH=(ssh -o BatchMode=yes -o ControlPath="$SOCKDIR/%h")
cerrar() {
  for br in "${BRIDGES[@]}"; do "${SSH[@]}" -O exit "$br" 2>/dev/null; done
  rm -rf "$SOCKDIR"
}
trap cerrar EXIT

# ---------------------------------------------------------------- 1. abrir conexiones
echo "Abriendo conexiones..."
for br in "${BRIDGES[@]}"; do
  "${SSH[@]}" -o ControlMaster=yes -o ControlPersist=60 -fN "$br" &
done
wait
for br in "${BRIDGES[@]}"; do
  if ! "${SSH[@]}" "$br" "sudo -n true" 2>/dev/null; then
    echo "ERROR: $br no responde o sudo pide contraseña. No se ha tocado ningún reloj."
    exit 1
  fi
done

# ---------------------------------------------------------------- 2. fijar la hora en paralelo
# Cada bridge toma "now" justo antes de su propio ssh, y todos se lanzan a la vez.
echo "Fijando $PHC en: ${BRIDGES[*]}"
for br in "${BRIDGES[@]}"; do
  (
    now=$(date +%s.%N)
    "${SSH[@]}" "$br" "sudo phc_ctl $PHC set $now" >/dev/null \
      || echo "ERROR: falló phc_ctl set en $br"
  ) &
done
wait

# ---------------------------------------------------------------- 3. comprobar
# offset ≈ PHC − punto medio de la ida y vuelta. Incertidumbre ≈ ± RTT/2 (se muestra).
echo
printf "%-6s %14s %12s\n" bridge "offset (ms)" "RTT (ms)"
for br in "${BRIDGES[@]}"; do
  (
    t0=$(date +%s.%N)
    phc=$("${SSH[@]}" "$br" "sudo phc_ctl $PHC get" 2>&1 | sed -n 's/.*clock time is \([0-9.]*\).*/\1/p')
    t1=$(date +%s.%N)
    if [ -z "$phc" ]; then echo "$br: no se pudo leer el PHC"; exit; fi
    awk -v b="$br" -v p="$phc" -v a="$t0" -v c="$t1" \
      'BEGIN { printf "%-6s %14.3f %12.3f\n", b, (p - (a + c) / 2) * 1e3, (c - a) * 1e3 }'
  ) &
done
wait
