# Definición de ingeniería y preparación para implementar

> Informe histórico de cierre de fase 0. El [plan vigente](implementation_plan.md) recoge las decisiones aprobadas después de la exploración, incluida la UART0 interactiva, el patrón A5 3C 42 96 y las fases 1–5.

## 1. Resumen ejecutivo

La línea base es una demostración automática en Arty Z7-10. Cortex-A9 ejecuta C standalone, publica cuatro palabras en una FIFO AXI4-Lite → AXI4-Stream y el IP propio transmite cuatro tramas SPI. La ILA registra las señales internas del FPGA. Esta etapa verifica herramientas y decisiones de diseño. Los gates de integración, compilación del proyecto y validación de placa se ejecutarán tras sus respectivas autorizaciones.

## 2. Inventario y autoridad

El repositorio arrancó limpio en `main`. Contiene `AGENTS.md`, `PROJECT_SPECIFICATION.md`, `INITIAL_PROMPT.md`, `README.md`, la consigna docente de una página en raíz y 21 PDF en `ClasesMicroArquitectura/`. La carpeta `references/` y los ZIP descritos en la especificación no están presentes. Se usaron los PDF sueltos y el árbol CLP externo en `C:\Users\mnnun\OneDrive\Desktop\CLP_TP_FINAL` como originales de solo lectura. La [trazabilidad académica](academic_traceability.md) y la [auditoría CLP](clp_reuse_analysis.md) identifican las fuentes y los criterios de aceptación.

## 3. Requisitos académicos

El PDF docente rige el alcance. El trabajo incluye HDL propio, transferencia iniciada por el Cortex-A9 desde C, simulaciones individuales e integrada, síntesis, implementación, bitstream y validación sobre FPGA. La entrega comprende informe PDF con evidencia y utilización, HDL propio sin fuentes generadas, C y exposición de diez minutos. La omisión de la demostración física afecta la calificación. Registrar con el docente el vínculo con el trabajo final de carrera o el acuerdo sobre una alternativa, y confirmar el tratamiento del SPI reutilizado y la fecha de exposición. Identificar por separado el adaptador nuevo, el maestro propio previo y cada IP de infraestructura AMD/Xilinx.

## 4. Arquitectura y flujo

```mermaid
flowchart LR
    CPU[Cortex-A9 C standalone] -->|M_AXI_GP0| IC[AXI Interconnect]
    IC -->|AXI4-Lite 32 bits| FIFO[AXI FIFO MM S 4.2]
    FIFO -->|AXIS 32 bits| AD[Adaptador AXIS propio]
    AD -->|START y byte| SPI[Maestro SPI CLP]
    SPI -->|BUSY y DONE| AD
    FIFO -.-> ILA[ILA nativa]
    AD -.-> ILA
    SPI -.->|MOSI SCLK CS_n| ILA
    ILA -.->|JTAG| PC[Hardware Manager]
```

El software escribe `0x000000A5`, `0x0000003C`, `0x00000042` y `0x00000081`, luego publica longitud `16` en bytes. La FIFO entrega cuatro beats. El adaptador extrae el lane bajo y aplica backpressure mientras el maestro está ocupado. Cada beat aceptado produce una trama con su propio CS_n. La ILA observa en paralelo. El alcance base mantiene MISO a `'0'`, RX abierto, sin pines SPI externos. Su demostración verifica la lógica en FPGA.

## 5. Contrato RTL y AXIS

| Bloque | Interfaz propuesta |
|---|---|
| `axis_to_spi` | Entradas `s_axis_aclk`, `s_axis_aresetn`, `s_axis_tdata(31 downto 0)`, `s_axis_tvalid`, `s_axis_tlast`; salida `s_axis_tready`. Salidas `spi_sclk`, `spi_mosi`, `spi_cs_n`, `dbg_start`, `dbg_busy`, `dbg_done`. Generic `HALF_PERIOD_CYCLES : integer := 100`, rango efectivo del maestro 2–65535. |
| `axis_adapter` | Entradas `aclk`, `aresetn`, `s_axis_tdata(31 downto 0)`, `s_axis_tvalid`, `s_axis_tlast`, `spi_busy`, `spi_done`; salidas `s_axis_tready`, `spi_tx_data(7 downto 0)`, `spi_start`. |
| Packager | VLNV propio propuesto `mys.local:user:axis_to_spi:1.0`. Bus esclavo `S_AXIS` tipo `axis:1.0`, cuatro bytes por beat. Mapear TDATA, TVALID, TREADY y TLAST; asociar `S_AXIS` y `s_axis_aresetn` al clock, con reset activo bajo. |

Usar VHDL-93 por defecto. Un flanco ascendente con TVALID y TREADY altos acepta el dato. La FSM ofrece READY en `IDLE` fuera de reset y con BUSY bajo, y guarda `TDATA(7 downto 0)` en ese flanco. En `START_SPI`, START dura un ciclo y el maestro captura en el siguiente flanco. En `WAIT_SPI`, READY y START permanecen bajos hasta observar DONE. Con reset activo, READY y START se mantienen bajos, se limpia el registro y vuelve a `IDLE` en el flanco. Un reset común durante la trama aborta esa transferencia; el emisor debe enviar un nuevo dato. TLAST marca fin de lote y no gobierna CS. En el perfil local habilitado no hay TKEEP, TSTRB, TDEST, TID o TUSER. Aceptar palabras completas, reservar los 24 bits superiores a cero en C y conservar los datos y TLAST mientras el emisor espera TREADY.

## 6. Contrato SPI y reloj/reset

Modo 0, 8 bits MSB primero, muestreo en subida de SCLK. Con `D=100` y `FCLK_CLK0=100 MHz`, el semiperíodo dura 100 ciclos (1 µs). En el flanco `n0` de aceptación de START, CS_n baja y aparece el bit 7. Primera subida `n0+D`, octava subida `n0+15D`, última bajada `n0+16D`, CS_n sube y DONE pulsa en `n0+17D`. CS_n permanece bajo 17 µs. En reposo CS_n alto y SCLK bajo. El reloj de SPI es una salida de protocolo.

Usar un solo reloj PL, incluyendo GP0/Interconnect, FIFO, IP, ILA y `slowest_sync_clk` de Processor System Reset. Conectar FCLK_RESET0_N directamente al reset externo y verificar que Vivado propaga su polaridad activa baja. Comprobar el valor de aux_reset_in y el DEFAULT_DRIVER=1 de dcm_locked, y usar `interconnect_aresetn` y `peripheral_aresetn` en los destinos correspondientes. Invertir `s_axis_aresetn` para el `rst` síncrono activo alto del maestro. Verificar frecuencia efectiva y reset del BD antes de sintetizar.

## 7. FIFO y software

Seleccionar `axi_fifo_mm_s:4.2`, AXI4-Lite 32 bits, canal TX data habilitado, RX y TX control deshabilitados, almacén y reenvío, profundidad 512 y sin conexión de IRQ. El límite publicado de TX con esta profundidad es 2032 bytes por paquete. C debe obtener el identificador de la instancia desde `xparameters.h`, buscar la configuración, inicializar con la dirección del BSP, deshabilitar IRQ y limpiar eventos pendientes. Esperar vacancia para el lote, escribir las cuatro palabras, publicar longitud y consultar finalización TX y errores con tiempos de espera acotados. Limpiar el estado antes del siguiente lote. Repetir el patrón aproximadamente cada segundo. Registrar fallo de FIFO y detener el envío ante un error. Usar `xil_printf` opcional como diagnóstico. El indicador de finalización TX solo acredita la transferencia hacia AXIS. El cierre de la última trama se mide con ILA. [PG080 4.2, registro TLR](https://docs.amd.com/api/khub/documents/yY1YEOorubpU37Urif01_Q/content#page=28).

## 8. UART interactiva

Viable como ampliación de software sujeta a aprobación. La consola usa el PS UART del preset, un puerto COM del puente USB-UART, 115200 8N1 y recepción por polling. Seleccionar la instancia real del BSP. Un menú permite ejecutar el patrón, enviar dos dígitos hexadecimales o una línea ASCII acotada. La opción de un byte escribe una palabra `0x000000XX` y usa `TLR=4`. El length mínimo publicado es un byte, pero una palabra completa mantiene el contrato AXIS y produce una sola trama. Para N caracteres usar N palabras y longitud `4*N`, con límite de aplicación menor o igual que 508 caracteres para esta FIFO. La prueba automática arranca sin esperar entrada del usuario. El periférico UART se verifica en placa con una captura disparada antes de enviar un carácter. La ampliación requiere conservar el gate del modo automático.

## 9. Verificación y despliegue

- **ModelSim.** Ejecutar el TB original intacto. El TB del adaptador controla handshake, lane bajo, START de un ciclo, dato estable, backpressure, beats pendientes, espera de DONE y reset durante WAIT. El integrado usa un scoreboard independiente que cuenta beats, START y tramas, verifica orden, 8 subidas y 8 bajadas por CS, 100 ciclos de semiperíodo, 1700 ciclos de CS, TLAST independiente y recuperación tras reset. Vaciar el estado del scoreboard para tramas abortadas. Añadir `0x96` para distinguir MSB de LSB. Usar aserciones, watchdog, marcadores finales, logs y WLF, con un caso negativo comprobado.
- **Vivado.** Cerrar RTL antes de empaquetar. Usar un preset Arty Z7-10 validado para DDR/MIO, crear el BD con PS7, GP0, Interconnect, FIFO, reset, IP e ILA. Validar mapa, interfaces y reloj/reset. Generar wrapper, bitstream, LTX, HDF y reportes de timing, DRC y utilización. Revisar WNS/WHS y paths no restringidos, además del consumo de BRAM de ILA. La comprobación de licencias del flujo de generación queda en el gate de Vivado.
- **SDK.** Importar el HDF resultante en XSCT 2018.3, crear BSP `standalone` para `ps7_cortexa9_0`, importar C, enlazar en DDR con el linker generado y verificar ELF y símbolos. Verificar las macros reales de FIFO y UART en el BSP generado. El [flujo de comandos](toolchain_workflow.md) detalla verificación local y ejecución futura.
- **JTAG.** La fase física requiere autorización y una placa identificada. Programar `.bit` volátil por JTAG, vincular el `.ltx` del mismo build, inicializar DDR y el PS desde `ps7_init.tcl` y ejecutar `ps7_post_config` cuando corresponda. Refrescar ILA con el FCLK activo. Descargar ELF conservando el procesador detenido, armar ILA y después continuar la ejecución. No efectuar resets globales con ILA armada.

## 10. Configuración y aceptación ILA

Probes nativas a 100 MHz: TDATA[31:0], TVALID, TREADY, TLAST, MOSI, SCLK, CS_n, START, BUSY y DONE. Total 41 bits. Usar 4096 muestras y trigger en flanco descendente CS_n, posición 256, para una trama de 1700 ciclos. Para cuatro tramas consecutivas, reservar 8192 muestras con posición 256 y 6809 ciclos desde el primer CS_n bajo al cuarto CS_n alto, con los tres gaps de 3 ciclos si el dato siguiente está disponible. Un planeamiento de 41 bits por 8192 muestras requiere al menos 10 capacidades nominales BRAM de 36 Kib. La asignación real, lógica de trigger y timing se miden en fase 2. Disparar en el primer handshake con TVALID=TREADY=1 y TDATA=0x000000A5 para fijar el inicio de lote. Aceptar solo si caben el pretrigger, las cuatro tramas con cada gap y el DONE final. Verificar BRAM y timing con Vivado. Si 8192 no cabe, capturar dos pares con 4096 muestras, disparando por separado en los handshakes de A5 y 42. Esto permite comprobar cada byte, con el orden completo corroborado por simulación. Con UART aprobada, armar primero y enviar `96` en hexadecimal para validar que hay una sola trama y su orden de bits. Exportar `.ila`, CSV y vista de forma de onda, registrar placa, herramienta y hashes bit/LTX/ELF. La captura base demuestra valores, orden de tramas y tiempos.

## 11. Estructura futura y fases

Usar `rtl/` para tres fuentes VHDL y `tb/` para tres bancos. `software/` llevará `main.c`, `spi_axis.c`, `spi_axis.h`. `scripts/modelsim/` llevará `run_all.do` y configuraciones de ondas; `scripts/vivado/` tendrá Tcl de creación, empaquetado, BD y build; `scripts/sdk/` tendrá Tcl de BSP y compilación; `scripts/hardware/`, sesiones Tcl de descubrimiento, descarga y captura. Un lanzador PowerShell pequeño puede resolver ejecutables parametrizados y archivar logs en `build/`. Excluir de Git los productos y repositorios IP generados. Guardar evidencia seleccionada en `results/` y el PDF y presentación en `docs/`. Separar el ZIP académico de un eventual paquete de demostración bit/LTX/ELF.

| Fase | Entrada | Cierre y evidencia |
|---|---|---|
| 1. RTL | Aprobación explícita, versión de ModelSim resuelta y hashes del maestro y TB | S1–S9, suites individuales e integrada; aserciones, caso negativo, logs y WLF. |
| 2. Integración | S1–S9 cerrados, preset y propiedades verificados | B1–B3, BD validado, síntesis e implementación completas, timing y DRC, bit/LTX/HDF y reportes. |
| 3. C | HDF del gate B3 | C1, BSP y ELF para Cortex-A9 reproducibles, revisión de símbolos y macros de configuración. UART solo con alcance aprobado. |
| 4. Placa | C1, placa detectada y autorización de JTAG | H1, C ejecutado en la placa y evidencias ILA reales del patrón, cuatro tramas de ocho bits con setup/hold. |
| 5. Entrega | Evidencias de gates previos y datos académicos confirmados | D1, informe y exposición de diez minutos, código entregable y guion que distingue RTL, implementación e ILA. |

## 12. Ajustes y decisiones pendientes

Aceptar explícitamente la versión instalada ModelSim Intel FPGA Starter Edition 2020.1 para fase 1, o aportar una instalación autorizada de 2020.3. La regresión original pasa en 2020.1 y esta exploración conserva la exigencia 2020.3 sin modificar los archivos de especificación. Registrar el inventario real, la versión FIFO 4.2, sus sidebands efectivos y el soporte para longitud 4 en la ampliación. Registrar el nombre local XLlFfio_LookupConfig y el requisito de verificar el marcador final de XSCT. Corregir la frase que atribuye al patrón automático capacidad de distinguir MSB de LSB. El patrón obligatorio se conserva. A5, 3C, 42 y 81 son simétricos bajo inversión de bits, igual que 00 y FF. Registrar explícitamente START entre los probes mínimos. Confirmar requisitos académicos pendientes y la disponibilidad física de JTAG. Usar el [inventario de entorno](environment.md) para las condiciones del preset, permisos y herramientas, y resolver cada gate antes de pasar al siguiente.

## 13. Veredicto

La Fase 1 queda preparada para aprobación una vez aceptada la versión operativa de ModelSim. Los ajustes documentales permiten implementar con el catálogo comprobado y medir el orden de bits. Se verificó que el preset y build de ejemplo se pueden reproducir por CLI. La validación final depende de aprovisionar el preset comprobado, generar los artefactos propios, detectar la placa y confirmar el tratamiento académico de la reutilización.

`READY_WITH_SPECIFICATION_ADJUSTMENTS`
