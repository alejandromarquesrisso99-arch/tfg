# SOC-E RELY-TSN12 — datos relevantes para el TFG

Fuente: `RELY-TSN12_datasheet.pdf` (hoja comercial de SOC-E, ref. TSN32.05).

- Puertos: 8x 10/100/1000BASE-T TSN, 4x 100/1000BASE-SFP TSN, 1x puerto de servicio (gestión fuera de banda).
- **1x salida PPS (conector SMA)** → útil para medir el error de sincronización del switch con osciloscopio/contador.
- Plataforma: Xilinx Zynq UltraScale+ MPSoC (4x A53, 2x R5F, FPGA 16 nm); funciones TSN implementadas en FPGA.
- Estándares TSN: 802.1AS, 802.1Qav (CBS), 802.1Qbv (TAS), 802.1Qci (PSFP), 802.1CB (FRER), 802.1Qcc.
- Gestión: web HTTPS, CLI por SSH, NETCONF/YANG, Syslog, estadísticas por puerto, port mirroring de entrada/salida.

## Manual de usuario (UG3532-RELY-TSN-12, doc. 23.1)
El PDF está en la rama `claude/serene-keller-dwvgms` (`docs/UG3532-RELY-TSN-12-v23.1.pdf`).
Páginas = numeración del documento.

### PPS
- Conector **SMA rotulado "PPS"** en el panel frontal, entre el botón Reset y el LED de estado (fig. 2.1, p. 4).
- Única configuración: `PPS Timer index` (p. 126): 0 = reloj del dominio primario, 1 = del secundario.
  Valor por defecto 0. Nota del manual: "Make sure that gPTP clock source is enabled" (no dice dónde).
- **El manual NO da**: nivel eléctrico, impedancia de salida, anchura del pulso ni retardo/alineación
  respecto al segundo. → Preguntar a SOC-E o medirlo (empezar con la entrada del osciloscopio a 1 MΩ).

### Latencias Tx/Rx (p. 127, tablas 8.1/8.2)
- Latencia de la PHY/SFP por velocidad. Por defecto: Tx/Rx 1 Gbps = 323/1690 ns; 100 Mbps = 629/2560 ns; 10 Mbps = 0/0.
- El manual solo dice "Optimum value calculated by SoC-e" (las referencias a tablas están rotas: "Tables ??").
  No explica cómo se calibran. Nuestros barridos indican sobrecompensación ≈ 104 ns en el delay → preguntar a SOC-E.

### One-step / two-step (pp. 120)
- Solo hay teoría genérica (y describe el mecanismo E2E Delay_Req de PTP, no el Pdelay de gPTP).
  **No hay ninguna opción para configurar one-step** en el manual → preguntar a SOC-E.

### Versión de 802.1AS y dominios
- Basado en IEEE 802.1AS-2020; admite **dos dominios** (primario y secundario), con priority1/2 propios.
  Tabla 8.1: escenario de un dominio ("802.1AS-2011"); tabla 8.2: multidominio.
- Multidominio: configurar con el servicio gPTP **parado en todos los equipos** y luego arrancarlo en cada uno;
  si no, el segundo dominio queda deshabilitado (p. 130). Relevante para la parte C (agregación multidominio).
- Rango de priority1/priority2: 0–255. Intervalos de Sync/Announce/Pdelay: de 128/s a 1 cada 8 s.
- `Ext. port configuration` + `Slave port`: fija a mano el puerto esclavo (sin BMCA).

### Persistencia de la configuración
- Los cambios en tiempo de ejecución se guardan: al apagar se guardan como `current` y se aplican al arrancar (p. 143).
  → **Apply changes es persistente.**
- Se pueden guardar configuraciones con nombre: web (Management → Configuration, p. 25; SAVE / SAVE & EXPORT en .zip)
  o CLI (`sys_conf save <nombre>`, `sys_conf list`, `sys_conf restore <nombre>`). Útil para guardar una
  configuración de referencia antes de cada experimento y volver a ella.

### Port mirroring (p. 70)
- Advanced Network → Port Management → Port Mirroring. Copia el tráfico de entrada y/o salida de uno o varios
  puertos a un puerto monitor. Sin verificar si copia las tramas gPTP (link-local, las consume el switch).

## Pendiente de preguntar a SOC-E
- PPS: nivel, impedancia, anchura y alineación con el segundo del reloj sincronizado.
- Origen de las latencias 323/1690 ns y si el path delay negativo se usa internamente o se recorta a 0.
- One-step: si está soportado y cómo se activa.
- Si el port mirroring incluye las tramas gPTP.
