# Notas de laboratorio (resumen mantenido por Claude)

Resumen del estado del montaje y de los resultados obtenidos. Las notas propias del
estudiante están en `bitacora.md`.

## Montaje (estado a 17/11/26)
- Figura: `figuras/montaje-lab.{svg,pdf,png}`.
- Red de instrumentación: PC dell-i5 — Zyxel — switches 90/91 (10.0.0.90/91, web) y nodo16p.
- Red TSN: 90↔91, 90(PORT_4)↔`enp4s0f3`, 91(PORT_4)↔`enp3s0f3`. En el 90, PORT_2 va al 91.
- nodo16p: dos ptp4l independientes.
  - `gPTP3.cfg` + `enp3s0f3` → `/dev/ptp11`, tag `eth3`, cuelga del 91 (2 saltos al GM).
  - `gPTP4.cfg` + `enp4s0f3` → `/dev/ptp15`, tag `eth4`, cuelga del 90 (1 salto al GM).
- GM fijado por BMCA (priority1): switch 90 (`70f8e7.d04f.d90000`). Switch 91 = `…d60000`.
  Nodo con `priority1 255`. Pendiente: anotar valores exactos de priority1 de 90 y 91.

## Primeras observaciones de ptp4l (≈30 s, régimen estable)
| | eth3 (vía 91) | eth4 (directo 90) |
|---|---|---|
| rms offset | ~5–12 ns | ~3–6 ns |
| max | ~9–23 ns | ~4–11 ns |
| freq | ≈ +73 870 ppb | ≈ +69 400 ppb |
| path delay | ~202 ns | ~212 ns |

Convergencia tras arranque: 4–6 s. Offsets = estimación interna del esclavo, no error real.

## Path delay = 0 ns en el enlace 90–91
- Se mantiene a 0 con cable de 30 cm y de 10 m → no es un retardo pequeño real.
- Barrido de `Rx latency 1Gbps` en PORT_2 del switch 90 (Tx = 323 sin tocar):

| Rx (ns) | delay 10 m | delay 30 cm |
|---|---|---|
| 1690 | 0 | 0 |
| 1490 | 42–50 | 0–2 |
| 1290 | 142–150 | 94–102 |
| 1090 | 242–250 | 194–202 |
| 890 | 342–350 | 294–302 |
| 690 | 442–450 | 394–402 |

- Pendiente 0,5 en ambos casos (como predice la fórmula de Pdelay).
- Valor real extrapolado con 1690: ≈ −54 ns (10 m) y ≈ −102 ns (30 cm) → el switch recorta negativos a 0.
- Separación entre rectas ≈ 48 ns / 9,7 m ≈ 5 ns/m (velocidad típica del cobre).
- Sobrecompensación de las latencias de fábrica ≈ 104 ns sobre el delay (suma de las 4 latencias ≈ 208 ns).
  No se puede repartir entre Tx/Rx ni entre switches con este método (asimetría indetectable por PTP).
- Lecturas oscilan en pasos de 8 ns → posible reloj de timestamping a 125 MHz (no verificado).
- Rx restaurada a 1690 al terminar (confirmar).

## Pendientes
- Saber si el switch usa internamente el valor negativo o el 0 recortado (comparar PHC del nodo / preguntar a SOC-E).
- Preguntar a SOC-E el origen de las latencias 323/1690 ns, one-step, versión 802.1AS, persistencia de la config.
- Gráfica de los barridos y tabla para la memoria (estudiante).

## Captura de 15 min, una muestra por Sync (19/11/26)
- `summary_interval -3` en `[global]` de gPTP3/4.cfg → una línea por Sync (8/s). Se comentó `gmCapable` (opción no reconocida por la versión de ptp4l usada).
- CSV generados con awk (`tiempo;offset;freq;delay`) y analizados en LibreOffice Calc.
- Observación cualitativa: el offset de eth4 (directo al GM) tiene bastante menos ruido que el de eth3 (vía switch 91).
  Pendiente: cuantificar (desviación típica, máx. absoluto) y comprobar el alineamiento temporal de las dos series.

## Offset con cable 90–91 de 30 cm vs 10 m (20/11/26)
- Muestras de 60 s: offset de ptp4l prácticamente idéntico con ambos cables.
- Esperable: el offset es la estimación interna del esclavo; un error constante del switch 91 (p. ej. por el
  recorte a 0 del path delay) no es visible desde el nodo. Tampoco cambia el ruido (el cable añade retardo fijo).
- No resuelve si el recorte a 0 afecta a la sincronización → necesita referencia externa:
  PPS de 90 y 91 (SMA) en osciloscopio con ambos cables (si hay recorte, el 91 se desplaza ≈ 48 ns más con 10 m).

## Idea: medir PHC11 − PHC15 desde el nodo (27/11/26)
- Los dos PHC del nodo están sincronizados al mismo GM por caminos de 1 y 2 saltos → su diferencia es una
  medida externa a ptp4l (incluye el error del 91 y, por tanto, el posible efecto del recorte del path delay).
- Lectura con ioctl `PTP_SYS_OFFSET_EXTENDED` (ternas sistema–PHC–sistema), secuencia A–B–A e interpolación
  para cancelar el reloj del sistema. Programa a escribir por el estudiante (C o Python).

## Cambio de montaje (27/11/26)
- La red pasa a tener 6 switches TSN y un mini PC con ptp4l como GM (priority1 mínima → gana siempre el BMCA).
- Pendiente: topología exacta (qué switch con cuál, IP de cada uno, dónde se conectan mini PC y nodo16p),
  priority1 de cada equipo, interfaz/PHC del mini PC. Actualizar la figura cuando se conozca.
- La figura `figuras/montaje-lab.*` y lo anterior de estas notas corresponden al montaje de 2 switches.

## Plan de medida con osciloscopio (PPS de los switches) (27/11/26)
- Referencia: PPS del switch conectado directamente al GM (el mini PC probablemente no saca PPS).
- Canal 1 = referencia (disparo), canales 2–4 = switches a k saltos; medir Δt entre flancos de subida con estadísticas.
- Calibrar: coaxiales de igual longitud + intercambio de canales (o T sobre la misma señal) para medir el skew propio.
- Usos: ruido vs nº de saltos; desplazamiento ≈ 48 ns al cambiar cable 30 cm→10 m (recorte path delay); deriva en holdover (parte B).
- Pendiente: nivel/impedancia del PPS y cómo activarlo (manual RELY-TSN12), canales y ancho de banda del osciloscopio.

## Medida PPS en extremos y en muchos puntos (01/12/26)
- Hay tarjetas de red de PC con salida PPS → se puede medir en el GM (mini PC) y en los nodos finales, no solo en switches.
  Pendiente: modelo de las tarjetas (y si tienen entradas de timestamp externo, EXTTS).
- Para muchos puntos: una DAQ típica (≤ MS/s, resolución µs) no basta; hace falta resolución de ns:
  osciloscopio de 4/8 canales, contador de intervalos de tiempo o time-tagger/TDC multicanal,
  o las entradas EXTTS de las propias tarjetas de red como marcadores de tiempo.

## Montaje de 6 bridges (02/12/26)
Figura: `figuras/montaje-lab-6br.{svg,pdf,png}`.
- Cadena TSN: mini PC (GM, priority1 = 1) — br90 — br62 — br91 — br67 — br92 — br68.
- Bridges entre GM y cada interfaz del nodo16p:

| Bridge | Nº bridges desde GM | Interfaz nodo | PPS accesible |
|---|---|---|---|
| br90 | 1 | enp3s0f3 | sí (SMA) |
| br62 | 2 | enp4s0f3 | interno |
| br91 | 3 | enp5s0f3 | sí (SMA) |
| br67 | 4 | enp6s0f3 | interno |
| br92 | 5 | enp3s0f2 | sí (SMA) |
| br68 | 6 | enp4s0f2 | interno |

- Instrumentación: Zyxel con PC, mini PC, los 6 bridges y nodo16p (gestión).
- PHC por interfaz (ethtool -T, 04/12/26): enp3s0f3 → ptp11, enp3s0f2 → ptp10, enp4s0f3 → ptp15, enp4s0f2 → ptp14,
  enp5s0f3 → ptp3, enp6s0f3 → ptp7. Todos distintos: cada puerto tiene su propio PHC (sin conflicto entre ptp4l).
- 04/12/26: reasignadas las interfaces del nodo (tabla actualizada).
- Osciloscopio 4 canales: GM (si su NIC saca PPS) + br90/br91/br92 → 0, 1, 3, 5 bridges a la vez.

## ptp4l vs gptp2d: "master offset" distinto en br68 (03/12/26)
- No miden lo mismo: gptp2d (switch) estima el desfase del br68 respecto a su maestro aguas arriba (enlace br67→br68),
  con su propio filtrado/criterio de signo; ptp4l (nodo) estima el del PHC de enp4s0f2 respecto al br68 (enlace br68→nodo).
  Ninguno es el error real respecto al GM → referencia externa (PPS).
- Posible causa adicional: si enp4s0f2 comparte PHC con enp4s0f3, dos ptp4l ajustan el mismo reloj → offsets anómalos.
- Pendiente: valores observados en ambos (orden de magnitud, signo, estabilidad).

## Osciloscopio disponible (laboratorio de abajo, 11/12/26)
- PROMAX OD-610: 100 MHz, **2 canales** (CH1, CH2) + EXT TRIG, entradas **BNC**.
- Pendiente de comprobar en su ficha: frecuencia de muestreo, impedancia de entrada (¿solo 1 MΩ?),
  medida automática de retardo entre canales con estadísticas, y puerto USB/LAN para exportar datos.
- Con 2 canales: CH1 = PPS de referencia (br90), CH2 = PPS del bridge a medir (br91/br92), uno cada vez.
- Material: 2 cables coaxiales SMA macho – BNC macho 50 Ω de igual longitud (o adaptadores SMA–BNC
  + cables BNC–BNC), una T BNC para calibrar y, si el PPS admite 50 Ω, terminadores pasantes BNC de 50 Ω.
- PPS de los switches: **SMA hembra** (rosca exterior, agujero central) → cables SMA macho – BNC macho 50 Ω.

## Primera captura con captura6.sh (prueba1, 60 s, descarte 10 s) (11/12/26)
| bridge | saltos | interfaz | n | media | σ | máx\|offset\| |
|---|---|---|---|---|---|---|
| br90 | 1 | enp3s0f3 | 528 | −0,16 | 9,92 | 34 |
| br62 | 2 | enp4s0f3 | 528 | −2,61 | 7,01 | 22 |
| br91 | 3 | enp5s0f3 | 529 | −0,06 | 7,77 | 25 |
| br67 | 4 | enp6s0f3 | 528 | −0,34 | 12,21 | 40 |
| br92 | 5 | enp3s0f2 | 528 | −0,23 | 11,97 | 42 |
| br68 | 6 | enp4s0f2 | 529 | −2,70 | 14,82 | 51 |
(ns). Script validado con hardware real.
- Tendencia creciente (≈7–10 → ≈15 ns) pero no monótona: br90 (1 salto) más ruidoso que br62/br91.
- Las dos interfaces de la tarjeta enp4 (br62, br68) tienen media ≈ −2,7 ns; el resto ≈ 0 → posible efecto de tarjeta.
- Pendiente: capturas de 15 min repetidas; intercambio de cables entre tarjetas para separar efecto tarjeta / efecto salto.

## Captura de 15 min (p1_6br) (11/12/26)
| bridge | saltos | interfaz | n | media | σ | máx\|offset\| |
|---|---|---|---|---|---|---|
| br90 | 1 | enp3s0f3 | 7085 | 0,43 | 10,10 | 34 |
| br62 | 2 | enp4s0f3 | 7085 | 0,36 | 6,88 | 24 |
| br91 | 3 | enp5s0f3 | 7085 | 0,49 | 8,26 | 28 |
| br67 | 4 | enp6s0f3 | 7085 | 0,48 | 12,54 | 46 |
| br92 | 5 | enp3s0f2 | 7085 | 0,43 | 12,52 | 50 |
| br68 | 6 | enp4s0f2 | 7085 | 0,37 | 15,00 | 58 |
- Medias ≈ +0,4 ns en todas: el −2,7 ns de enp4 en la prueba de 60 s no se repite (ventana corta).
- Patrón de σ igual que en 60 s → reproducible. br90 sigue por encima de br62/br91.
- Ajustes (sin br90, n = 2–6): lineal σ ≈ 2,8 + 2,05·n (r = 0,96, res. rms 0,8 ns);
  √n: σ ≈ 5,7·√n (res. rms 1,1 ns). Con 5 puntos no se distinguen con claridad.
- El exceso de br90 es local (no se propaga a br62 y siguientes): enlace br90→nodo, puerto de br90 o enp3s0f3.
  → Experimento de intercambio de cables br90 ↔ br62.

## Intercambio br90 ↔ br62 en el nodo (p3_swap, 15 min) (11/12/26)
| bridge | saltos | interfaz | n | media | σ | máx\|offset\| |
|---|---|---|---|---|---|---|
| br90 | 1 | **enp4s0f3** | 7093 | 0,18 | 9,98 | 32 |
| br62 | 2 | **enp3s0f3** | 7093 | 0,21 | 7,01 | 25 |
| br91 | 3 | enp5s0f3 | 7085 | 0,19 | 8,33 | 29 |
| br67 | 4 | enp6s0f3 | 7093 | 0,20 | 12,36 | 43 |
| br92 | 5 | enp3s0f2 | 7085 | 0,22 | 12,35 | 44 |
| br68 | 6 | enp4s0f2 | 7085 | 0,18 | 15,01 | 60 |
- El exceso de ruido **sigue a br90** (≈10 ns) y no a la interfaz del nodo → descartada la tarjeta del nodo.
- Resto de σ prácticamente iguales a p1 (diferencias ≤ 0,2 ns) → medida muy reproducible.
- Causas que quedan: puerto de br90 hacia el nodo (velocidad negociada, configuración), o el cable br90–nodo.

## Path delay bridge→nodo según serie de switch (11/12/26)
- En ptp4l del nodo: bridges 9X (br90/91/92) ≈ +207 ns; bridges 6X (br62/67/68) ≈ −370 ns (negativo).
- Diferencia ≈ 577 ns. Hipótesis: los 6X compensan ≈ 1,15 µs más de latencia que los 9X.
  Coincide con aplicar las latencias de 100 Mbps (629 + 2560 = 3189) en lugar de las de 1 Gbps (323 + 1690 = 2013):
  diferencia 1176 ns → 588 ns en el delay (observado 577). **Sin verificar.**
- Si la diferencia es Tx/Rx asimétrica, introduce un error constante (cientos de ns) invisible para ptp4l,
  que se acumularía en la cadena (enlaces 90→62, 62→91, 91→67, ...). Comprobar con PPS br90 vs br91.
- Pendiente: latencias configuradas, velocidad de enlace, modelo y firmware de los 6X frente a los 9X.

### 2026-12-11 — Latencias configuradas en br90 (9X) y br62 (6X)

| Bridge | Puerto → destino | Tx/Rx 10M | Tx/Rx 100M | Tx/Rx 1G |
|---|---|---|---|---|
| br90 | P2 → nodo, P4 → br62, P6 → miniPC (GM) | 0/0 | 629/2560 | 323/1690 |
| br62 | P0 → nodo, P1 → br90, P2 → br91 | 0/0 | 629/2560 | 323/1690 |

- Los dos tienen los valores de fábrica, idénticos en todos los puertos.
- **Hipótesis "los 6X tienen puestas las latencias de 100 Mbps" → descartada** a nivel de configuración.
- Lo que queda por explicar (−370 ns en 6X frente a +207 ns en 9X):
  1. que el enlace de los 6X se negocie a 100 Mbps (el switch aplicaría entonces 629/2560) → comprobar con `ethtool`;
  2. que el delay siga a la interfaz/NIC del nodo y no al switch → mirar la columna delay de la prueba p3 (swap br90↔br62);
  3. diferencia de hardware/firmware entre series (los valores "óptimos" de fábrica no valdrían igual para ambas) → pregunta para SOC-E.
- El +207 ns de los 9X tampoco es el valor físico (cable corto ≈ pocos ns): ptp4l en el nodo no compensa la latencia de su NIC (ingressLatency/egressLatency = 0). Lo que importa es la diferencia entre series.
- El delay medido es la media ida/vuelta: no dice nada de la asimetría, que es lo que desplaza la hora. Solo el PPS puede medirlo.
- **Resultado (2026-12-11):** todos los enlaces del nodo van a 1000 Mb/s, y en el swap p3 el −370 ns **se queda con br62**, no con la interfaz.
  → Se descartan la velocidad del enlace y la NIC del nodo. **La causa está en el switch 6X** (hardware, firmware o tipo de puerto).
  - Siguiente prueba: en br62, pasar el cable del nodo de PORT_0 a otro puerto libre (p. ej. PORT_3) y ver si el delay cambia. Así se sabe si depende del puerto o de todo el switch.
  - Apuntar modelo, revisión HW y firmware de los 6X y los 9X.
  - El delay no reparte la diferencia (≈1150 ns en Tx+Rx) entre Tx y Rx; para eso hace falta el PPS.
- **Prueba de puerto (2026-12-11):** con el nodo en br62 **PORT_3**, path delay ≈ **+202 ns** (≈ el +207 de los 9X). En PORT_0 daba −370 ns.
  → **El problema depende del puerto, no de la serie 6X.** PORT_0 (y quizá otros) tiene un retardo real distinto al que suponen las latencias de fábrica (≈1150 ns menos en Tx+Rx).
  - Pendiente: puertos del nodo en br67 y br68 (¿PORT_0?), probar PORT_1 de br62 aislado, y revisar los enlaces entre bridges que usan PORT_0/1 (br62 P1 → br90).
  - Pregunta para SOC-E: ¿PORT_0/1 tienen un PHY o una ruta interna distinta (p. ej., SFP/combo o switch externo)?
- **Corrección (2026-12-11):** al volver a conectar br62 en PORT_0 → también +202 ns. En br67, pasar de PORT_0 a PORT_3 → sigue en −370 ns.
  → **La hipótesis del puerto queda descartada.** El −370 aparece o desaparece según el estado del enlace o del switch, no según el puerto físico.
  - Hipótesis nueva (sin verificar): gptp2d aplica en algunos puertos las latencias de **100 Mbps** aunque el enlace vaya a 1 Gbps (p. ej., guardó la velocidad durante la autonegociación). Encaja con la cifra: 588 ns predichos frente a 577 ns observados.
  - Prueba en curso: reboot de todos los switches + captura de 1 min → ver qué bridges salen en −370.
- **Revisión (2026-12-11):** tras volver a la configuración base (sin el swap br90↔br62) y reiniciar: **6X → −370 ns, 9X → +205 ns**, igual que antes.
  - Las pruebas de puerto de br62 **no son válidas**: se hicieron con el swap todavía puesto y con `-i enp4s0f3`, que en ese momento iba a **br90**. El +202 era el delay de br90.
  - La prueba válida es la de br67 (PORT_0 → PORT_3: sigue en −370). → No es el puerto.
  - Conclusión: el −370 depende de la **serie del switch (6X)**, es reproducible tras reboot y no depende del puerto, de la NIC del nodo ni de la velocidad del enlace.
  - Prueba propuesta (reversible): en un 6X de final de cadena, poner temporalmente las latencias de **100M** = 323/1690 en el puerto del nodo. Si el delay pasa a ≈ +205 → gptp2d del 6X usa los campos de 100M a 1 Gbps (bug de firmware). Restaurar 629/2560 después.
- **Prueba propuesta por Alejandro (2026-12-15):** forzar los enlaces nodo–bridge a 100 Mbps y comparar los delays de 6X y 9X.
  - Si coinciden → apoya que el 6X aplica a 1 Gbps la tabla de 100M (a 100M ambas series usan la misma tabla).
  - Si siguen distintos → apunta a una diferencia de hardware.
  - Forzar desde el nodo sin desactivar la autonegociación (evita el desajuste de dúplex): `ethtool -s IFACE advertise 0x008`; para restaurar, `advertise 0x02f`.
- **Resultado a 100 Mbps (2026-12-15):** br92 ≈ +207 ns, br68 ≈ −370 ns, **los mismos valores que a 1 Gbps** (pendiente confirmar con `ethtool` que el enlace iba realmente a 100 Mb/s).
  - Si se confirma: la diferencia (≈577 ns) **no depende de la velocidad** → se descarta la hipótesis de la tabla de 100M. Apunta a un retardo fijo propio del hardware o firmware del 6X.
  - Raro que el valor absoluto no cambie con la velocidad (el retardo de los PHY y de la NIC del nodo sí debería cambiar) → motivo extra para verificar la velocidad.
- **Corrección (2026-12-15):** la prueba anterior se hizo con los enlaces todavía a 1000 Mb/s. Repetida a 100 Mb/s de verdad:
  - br68 (6X): delay ≈ **+500 ns** (a 1G: −370 → cambio de ≈ +870 ns, igual que Rx100M − Rx1G = 2560 − 1690; puede ser coincidencia).
  - br92 (9X): ptp4l del nodo **no sincroniza y pasa a GM él mismo**. Hipótesis: delay > `neighborPropDelayThresh` (800 ns en la cfg gPTP habitual) → puerto no asCapable → se ignoran Announce/Sync.
  - Pendiente: medir el delay de br92 a 100M subiendo el umbral (`--neighborPropDelayThresh=100000`) o mirarlo en la web del switch.
- **br92 a 100 Mb/s (2026-12-15):** la web del switch marca un delay de **1251 ns** (> 800 ns → no asCapable; explica que el nodo no sincronice).
  - Resumen de los delays:

    | Serie | 1 Gb/s | 100 Mb/s | Cambio |
    |---|---|---|---|
    | 9X (br92) | +207 | +1251 (web) | +1044 |
    | 6X (br68) | −370 | +500 (nodo) | +870 |
    | Diferencia | 577 | 751 | |

  - La diferencia entre series **cambia con la velocidad** → no es un retardo fijo ni la tabla de 100M. Apunta a un hardware distinto (¿PHY?) cuyas latencias reales no encajan igual con los valores de fábrica. Pregunta para SOC-E.
  - Ojo: br92 se midió en la web del switch y br68 en ptp4l del nodo. En teoría ambos lados miden el mismo delay medio (los dos suman las cuatro latencias), pero conviene confirmar br68 a 100M en la web.
- Restaurado a 1 Gb/s: br92 ≈ +210 ns, br68 ≈ −375 ns (vuelven a los valores de antes; la prueba es reversible).

## Ruido de más en br90: cable descartado (18/12/26)
- Cable br90→nodo cambiado por uno igual al resto: **sin diferencia medible** en la σ de br90.
- Ya descartados: NIC/interfaz del nodo (swap p3) y cable. El exceso es propio de br90 o de lo que tiene delante.
- Hipótesis siguiente (sin verificar): br90 es el único conectado directamente al GM (mini PC). El ruido podría venir de los Sync del mini PC (¿timestamping por hardware?, ¿phc2sys/chrony tocando su PHC?).

## Para el análisis de datos: Time Series Analysis (18/12/26)
- Apuntado por Alejandro para cuando toque analizar las series (offset, freq y delay de ptp4l; más adelante, PPS).
- Usos posibles en estas capturas: tendencia y deriva (separar el error lento del ruido), autocorrelación (si las muestras son independientes, lo que afecta al ajuste lineal frente a √n), espectro del offset y métricas de estabilidad típicas de sincronización (desviación de Allan / TDEV, MTIE).
- Pendiente: concretar herramienta o referencia cuando empecemos el análisis.

## Medidas PPS del experimento 0 (21/12/26)
Osciloscopio Siglent SDS1104X HD. PPS de cada bridge respecto al de br90; negativo = el esclavo va **adelantado**.
Falta la calibración por cruce de cables: las cifras de decenas de ns son provisionales. gPTP en two-step.

| Montaje | PPS |
|---|---|
| br90 → br62 → br91 (2 enlaces 9X–6X) | ≈ −1,35 µs |
| br90 → br62 → br91 → br67 → br92 (4 enlaces 9X–6X) | ≈ −2,70 µs |
| br90 → br91 directo | ≈ −100 ns de media |
| br90 → br91, RJ45–RJ45 | −30 … −145 ns |
| br90 → br91, SFP–RJ45 (sin confirmar qué extremo era el SFP) | −548 … −600 ns |
| br90 → br91, SFP–SFP | −548 … −600 ns |

## Hipótesis: el error del PPS lo causa el recorte a 0 del path delay (22/12/26) — SIN VERIFICAR
- El esclavo calcula su hora como hora del Sync + path delay. Si el delay medido es negativo y el switch usa 0,
  suma de más |delay| y queda **adelantado** esa cantidad. Cada enlace añade la suya y el error se acumula.
- Predicción con datos anteriores al PPS (suponiendo Tx y Rx igual de descompensadas en cada puerto):
  - 9X–9X con 30 cm: delay extrapolado −102 ns → −102 ns en el PPS (medido ≈ −100).
  - 9X–6X: −102 + (−370 − 207) = −679 ns por enlace → 2 enlaces −1,36 µs (medido −1,35); 4 enlaces −2,72 µs (medido −2,70).
- **No explica todo:** con SFP–SFP a −575, el caso mixto debería dar ≈ −340 ns, no −575. Faltaría una asimetría Tx/Rx
  de ≈ 235 ns en el puerto SFP; en ese caso, invertir los extremos (br90 RJ45, br91 SFP) daría ≈ −105 ns.
- Corrige el modelo del chat del 21/12: sin recorte, lo que desplaza la hora es la diferencia Rx − Tx de cada puerto, no la suma.

### Banco solo con 9X: predicciones para br90 → br91, RJ45
Mismo cable en todas las pruebas; la longitud no se estudia (decisión de Alejandro, 22/12/26).
Rx 1G de fábrica = 1690. Se cambia solo en los dos puertos del enlace.

| Prueba | Rx br90 | Rx br91 | Path delay | PPS si hay recorte | PPS si no lo hay |
|---|---|---|---|---|---|
| A. Base | 1690 | 1690 | 0 | −102 | 0 |
| B. Rx bajada en los dos | 1580 | 1580 | ≈ 8 | 0 | 0 |
| C. Rx bajada solo en br90 | 1470 | 1690 | ≈ 8 | −110 | −110 |
| D. Rx bajada solo en br91 | 1690 | 1470 | ≈ 8 | +110 | +110 |

(ns). Una asimetría fija o un desfase entre salidas PPS sumaría lo mismo a todas las filas: cuentan las **diferencias** respecto a A.
