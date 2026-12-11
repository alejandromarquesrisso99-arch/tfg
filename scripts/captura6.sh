#!/bin/bash
# captura6.sh — Captura simultánea de ptp4l en las 6 interfaces del nodo16p.
#
# Uso:      ./captura6.sh NOMBRE DURACION_S [DESCARTE_S]
# Ejemplo:  ./captura6.sh p1_6br 900          (15 min, descarta 30 s iniciales en el resumen)
#           ./captura6.sh prueba 60 10
#
# Ejecutar en el nodo16p, dentro de tmux, en la carpeta donde están los gPTP_brXX.cfg.
# Genera en ./NOMBRE/:
#   NOMBRE_brXX.log   salida cruda de ptp4l
#   NOMBRE_brXX.csv   tiempo;offset;freq;delay (solo estado s2, coma decimal para LibreOffice ES)
#   resumen.csv       n, media, sigma, rms y máx. |offset| por bridge (tras el descarte)
#   metadatos.txt     fecha, duración, versión de ptp4l, mapa bridge-interfaz-PHC, copia de los .cfg
#
# Ctrl+C en cualquier momento para los ptp4l y genera los CSV con lo capturado.

set -u

# ---------------------------------------------------------------- configuración
BRIDGES=(br90 br62 br91 br67 br92 br68)
declare -A IFACE=(
  [br90]=enp3s0f3
  [br62]=enp4s0f3
  [br91]=enp5s0f3
  [br67]=enp6s0f3
  [br92]=enp3s0f2
  [br68]=enp4s0f2
)
declare -A SALTOS=( [br90]=1 [br62]=2 [br91]=3 [br67]=4 [br92]=5 [br68]=6 )
ESPERA_ARRANQUE=20      # s antes de comprobar que los 6 ptp4l funcionan

# ---------------------------------------------------------------- argumentos
if [ $# -lt 2 ]; then
  echo "Uso: $0 NOMBRE DURACION_S [DESCARTE_S]"
  exit 1
fi
NOMBRE=$1
DURACION=$2
DESCARTE=${3:-30}
if ! [[ "$DURACION" =~ ^[0-9]+$ && "$DESCARTE" =~ ^[0-9]+$ ]]; then
  echo "ERROR: DURACION y DESCARTE deben ser números enteros de segundos."
  exit 1
fi
DIR=$NOMBRE
if [ -e "$DIR" ]; then
  echo "ERROR: ya existe '$DIR'. Usa otro NOMBRE para no sobrescribir una captura."
  exit 1
fi

# ---------------------------------------------------------------- comprobaciones previas
for b in "${BRIDGES[@]}"; do
  [ -f "gPTP_$b.cfg" ] || { echo "ERROR: no encuentro gPTP_$b.cfg en $(pwd)"; exit 1; }
  ip link show "${IFACE[$b]}" >/dev/null 2>&1 || { echo "ERROR: no existe la interfaz ${IFACE[$b]} ($b)"; exit 1; }
done
if pgrep -x ptp4l >/dev/null; then
  echo "ERROR: ya hay ptp4l en marcha:"; pgrep -a -x ptp4l
  echo "Páralos primero (sudo pkill -x ptp4l)."
  exit 1
fi
echo "Contraseña de sudo (solo se pide una vez):"
sudo -v || exit 1
mkdir -p "$DIR"

# ---------------------------------------------------------------- metadatos
META=$DIR/metadatos.txt
{
  echo "Captura:          $NOMBRE"
  echo "Inicio (local):   $(date '+%F %T %Z')"
  echo "Uptime al inicio: $(cut -d' ' -f1 /proc/uptime) s  (referencia para las marcas ptp4l[...])"
  echo "Duración pedida:  $DURACION s   Descarte en resumen: $DESCARTE s"
  echo "Host:             $(hostname)"
  echo "ptp4l:            $(ptp4l -v 2>&1 | head -1)"
  echo
  echo "bridge  saltos  interfaz   PHC"
  for b in "${BRIDGES[@]}"; do
    phc=$(ethtool -T "${IFACE[$b]}" 2>/dev/null | awk -F': *' '/Hardware Clock/{print "/dev/ptp"$2}')
    printf "%-7s %-7s %-10s %s\n" "$b" "${SALTOS[$b]}" "${IFACE[$b]}" "${phc:-?}"
  done
} > "$META"
for b in "${BRIDGES[@]}"; do cp "gPTP_$b.cfg" "$DIR/"; done

# ---------------------------------------------------------------- parada (también con Ctrl+C)
PIDS=()
parar() {
  if [ ${#PIDS[@]} -gt 0 ]; then
    sudo kill "${PIDS[@]}" 2>/dev/null
    sleep 1
    sudo kill -9 "${PIDS[@]}" 2>/dev/null
  fi
  echo "Fin (local):      $(date '+%F %T %Z')" >> "$META"
  echo "Uptime al final:  $(cut -d' ' -f1 /proc/uptime) s" >> "$META"
}

generar_csv() {
  echo "Generando CSV y resumen..."
  echo "bridge;saltos;interfaz;n;media_ns;sigma_ns;rms_ns;max_abs_ns" > "$DIR/resumen.csv"
  for b in "${BRIDGES[@]}"; do
    log=$DIR/${NOMBRE}_$b.log
    csv=$DIR/${NOMBRE}_$b.csv
    # CSV completo (solo s2)
    { echo "tiempo;offset;freq;delay"
      awk '/master offset/ && / s2 / {
             t=$1; gsub(/ptp4l\[|\]:/,"",t); sub(/\./,",",t)
             for(i=1;i<=NF;i++){ if($i=="offset")o=$(i+1); if($i=="freq")f=$(i+1); if($i=="delay")d=$(i+1) }
             print t";"o";"f";"d }' "$log"
    } > "$csv"
    # Resumen: descarta los primeros DESCARTE s desde la primera muestra s2
    awk -v b="$b" -v s="${SALTOS[$b]}" -v ifc="${IFACE[$b]}" -v desc="$DESCARTE" '
      /master offset/ && / s2 / {
        t=$1; gsub(/ptp4l\[|\]:/,"",t); t+=0
        if (t0=="") t0=t
        if (t - t0 < desc) next
        for(i=1;i<=NF;i++) if($i=="offset") o=$(i+1)+0
        n++; sum+=o; sq+=o*o; a=(o<0?-o:o); if(a>mx) mx=a
      }
      END {
        if (n==0) { printf "%s;%s;%s;0;;;;\n", b, s, ifc; exit }
        m=sum/n; v=(n>1)?(sq-n*m*m)/(n-1):0; if(v<0)v=0
        line=sprintf("%s;%s;%s;%d;%.2f;%.2f;%.2f;%d", b, s, ifc, n, m, sqrt(v), sqrt(sq/n), mx)
        gsub(/\./, ",", line); print line
      }' "$log" >> "$DIR/resumen.csv"
  done
  echo
  column -t -s';' "$DIR/resumen.csv" 2>/dev/null || cat "$DIR/resumen.csv"
  echo
  echo "Ficheros en: $(pwd)/$DIR"
}

trap 'echo; echo "Interrumpido: parando ptp4l..."; parar; generar_csv; exit 130' INT TERM

# ---------------------------------------------------------------- arranque
echo "Arrancando 6 instancias de ptp4l..."
for b in "${BRIDGES[@]}"; do
  sudo -n ptp4l -f "gPTP_$b.cfg" -i "${IFACE[$b]}" -m > "$DIR/${NOMBRE}_$b.log" 2>&1 &
done
sleep 2
for b in "${BRIDGES[@]}"; do
  pid=$(pgrep -x ptp4l -a | awk -v c="gPTP_$b.cfg" '$0 ~ c {print $1; exit}')
  [ -n "$pid" ] && PIDS+=("$pid")
done

echo "Esperando ${ESPERA_ARRANQUE} s para comprobar que todos sincronizan..."
sleep "$ESPERA_ARRANQUE"
FALLO=0
for b in "${BRIDGES[@]}"; do
  log=$DIR/${NOMBRE}_$b.log
  if ! pgrep -x ptp4l -a | grep -q "gPTP_$b.cfg"; then
    echo "  $b: ptp4l NO está en marcha. Últimas líneas:"; tail -n 3 "$log" | sed 's/^/    /'; FALLO=1
  elif ! grep -q ' s2 ' "$log"; then
    echo "  $b: en marcha pero aún sin estado s2 (puede tardar). Última línea:"; tail -n 1 "$log" | sed 's/^/    /'
  else
    echo "  $b: OK ($(tail -n 1 "$log" | grep -o 'master offset *-\?[0-9]*'))"
  fi
done
if [ $FALLO -eq 1 ]; then
  echo "Algún ptp4l ha fallado. Paro todo."
  parar; exit 1
fi

# ---------------------------------------------------------------- captura
FIN=$(( $(date +%s) + DURACION ))
echo "Capturando $DURACION s (fin previsto: $(date -d @$FIN '+%T')). Ctrl+C para parar antes."
while [ "$(date +%s)" -lt "$FIN" ]; do
  RESTAN=$(( FIN - $(date +%s) ))
  printf "\r  Quedan %4d s  " "$RESTAN"
  sudo -n -v 2>/dev/null     # mantiene viva la sesión de sudo para poder parar al final
  sleep 10 & wait $!
done
echo

parar
generar_csv
