# TFG — Sincronización de reloj tolerante a fallos en redes TSN (gPTP)

Grado en Ingeniería Electrónica Industrial y Automática.
Caracterizar gPTP (IEEE 802.1AS) sobre switches TSN reales, inyectarle fallos y
proponer un mecanismo que mejore su tolerancia a fallos. Detalle → [docs/objetivos.md](docs/objetivos.md).

## Normas de uso de la IA (obligatorias, fijadas por la dirección del TFG)
La IA puede usarse para: complementar la búsqueda bibliográfica, asistir en la
programación, corregir textos y generar materiales complementarios (figuras).

- **El estudiante aporta siempre la primera versión** de textos e implementaciones.
  Claude revisa, corrige, sugiere y explica; no redacta capítulos ni escribe código
  de cero en su lugar.
- El estudiante supervisa todo resultado y debe poder explicar y justificar la ayuda recibida.
- Citar solo fuentes verificables; señalar explícitamente cualquier dato no verificado.
  No inventar referencias, DOIs ni resultados.
- Mantener registro de la ayuda recibida en [docs/registro-ia.md](docs/registro-ia.md).

## Mapa de documentación (leer solo cuando la tarea lo requiera)
| Fichero | Contenido | Cuándo leerlo |
|---------|-----------|---------------|
| [docs/objetivos.md](docs/objetivos.md) | Objetivo general y fases A, B y C | Planificar trabajo o situar una tarea en el TFG |
| [docs/referencias.md](docs/referencias.md) | Referencias base (802.1AS, 802.1ASdm, RTAS'17, ISORC'21, linuxptp) | Dudas teóricas, citas, bibliografía |
| [docs/bitacora.md](docs/bitacora.md) | Notas del estudiante por fecha: dudas, hallazgos, problemas del lab | Retomar el trabajo o responder dudas abiertas |
| [docs/registro-ia.md](docs/registro-ia.md) | Tabla de ayuda recibida de la IA | Al terminar cada tarea (añadir fila) |
| [docs/hardware/RELY-TSN12.md](docs/hardware/RELY-TSN12.md) | Resumen del switch SOC-E RELY-TSN12 y lo que falta por averiguar | Configuración del switch, one-step, PPS, gPTP en el switch |
| `docs/hardware/RELY-TSN12_datasheet.pdf` | Hoja de datos comercial (fuente del resumen) | Solo si el resumen no basta |
| `docs/UG3532-RELY-TSN-12-v23.1.pdf` | Manual de usuario del RELY-TSN12 (pendiente de resumir) | Configuración detallada del switch |

## Convenciones
- Información nueva sobre un tema → a su fichero en `docs/`, no a este; aquí solo se añade la fila al mapa.
- Hardware: un `.md` resumen por equipo en `docs/hardware/`, junto a su PDF fuente.
