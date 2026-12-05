# Trabajo práctico final — Microarquitecturas y Softcores
## Especificación técnica
**Versión 2.0 | 5 de diciembre de 2026 | Alcance aprobado para fases 1–5**

## 1. Objetivo y autoridad de requisitos
Diseñar, simular, implementar y validar un IP Core propio AXI4-Stream → SPI en Arty Z7-10, alimentado por una aplicación C bare-metal ejecutada en Cortex-A9. Observar MOSI, SCLK y CS_n con ILA. Reutilizar el maestro SPI propio entregado en Circuitos Lógicos Programables (CLP). El profesor propuso AXIS de entrada, SPI de salida e ILA. El alumno aprobó incluir UART0 interactiva para la demostración. El PDF del TP prevalece en requisitos académicos.

Fuentes originales revisadas en fase 0: PDF docente en la raíz, 21 PDF en `ClasesMicroArquitectura/` y el proyecto externo `C:\Users\mnnun\OneDrive\Desktop\CLP_TP_FINAL`. La orientación docente aportada describe el conversor. El vínculo concreto con el trabajo final de carrera o la alternativa consensuada y la aceptación docente de reutilización deben registrarse cuando se confirmen.

## 2. Trazabilidad académica
| Requisito (PDF, p. 1) | Solución | Evidencia de cierre |
|---|---|---|
| General: Cortex-A9, PS–PL, transferencia con C | PS7, GP0, FIFO MM→AXIS, IP propio | BD, HDF, C, ELF, captura hardware |
| 1. Bloque consensuado | Conversor AXIS→SPI | Descripción y confirmación docente; relación con carrera o alternativa |
| 2. HDL | VHDL propio | Fuentes legibles |
| 3. Terceros afectan nota | SPI propio reutilizado + adaptador propio; infraestructura Xilinx identificada | Tabla de autoría, no atribuirse IP comerciales |
| 4. Simular componentes | TB maestro y TB adaptador separados | Logs, capturas reales |
| 5. Simular bloque principal | TB AXIS→SPI integrado | Scoreboard y capturas |
| 6. Síntesis, implementación, bit | Vivado 2018.3 | Logs, DRC, timing, bitstream |
| 7. Aplicación C | SDK 2018.3, standalone Cortex-A9 | Fuente, compilación ELF, ejecución |
| 8a–d. Documento | Explicación, diagramas, capturas simulación, recursos | PDF final con evidencia real |
| 9. Configurar y validar FPGA (omisión afecta nota) | JTAG + ILA | Captura de bytes reales; obligatorio como meta del proyecto |
| 10. Última clase, exposición de 10 min | Presentación + demostración | Diapositivas y guion cronometrado; fecha exacta no suministrada |

Entregables académicos según el PDF docente: informe PDF, HDL implementado sin fuentes generadas por herramientas, C y presentación. Conservar bit/ELF/HDF/LTX para uso local en un paquete de demostración separado.

## 3. Alineación con el material docente
Los 21 PDF de clase incluyen las siguientes referencias.
| Material | Aplicación y límites |
|---|---|
| lab1.pdf, introducción y pasos 1–2 | Arty Z7-010, ARM Cortex-A9, board preset, DDR3, Fixed IO, SDK. El laboratorio indica Vivado 2018.1; adaptar a 2018.3 instalado. |
| lab2.pdf, pasos 2-1-5/2-1-7 | Habilitar M_AXI_GP0, FCLK_CLK0, FCLK_RESET0_N. Reloj solicitado de 100 MHz; usarlo en este proyecto. Sustituir GPIO por FIFO. |
| lab3.pdf, introducción y flujo | IP Packager, modificar e incorporar IP propia. El ejemplo es AXI4-Lite, no AXIS; adaptar la interfaz como pide el profesor. BRAM adicional no exigida. |
| lab4.pdf, introducción | Aplicación SDK, ELF, descarga y prueba. No replicar BRAM ni linker especial: usar DDR por defecto. |
| lab5.pdf, introducción | Polling del timer y depuración SDK. Puede usarse delay de BSP y depuración; no añadir periférico timer PL ni botones. |
| Arquitectura_Zynq.pdf | PS/PL, puertos AXI, espacio de direcciones y sección «La Interfaz AXI — AXI4-Stream». |
| Creando_y_Agregando_IP_Personalizada.pdf | Plantillas Lite/Full/Stream y empaquetado; usar IP propio real, no solo módulo de referencia final. |
| Extendiendo_el_Sistema_Embebido_dentro_de_la_PL.pdf | Integración de periféricos e infraestructura AXI. |
| Bancos_de_prueba.pdf | Estímulos y verificación de resultados; TB autoevaluables. |
| Diseno_Sistemas_Embebidos_Vivado.pdf, Ambiente_de_Desarrollo_de_Software.pdf, Desarrollo_y_Depuracion_de_Software.pdf | Flujo general Vivado/SDK y depuración. |
| 02_Verilog.pdf, Asignacion_de_senales.pdf, Paquetes.pdf | Fundamentos HDL; no obligan a usar Verilog ni paquetes adicionales. |

El proyecto demuestra la integración aprendida en las prácticas sin copiar todos sus periféricos. No se afirma que las prácticas enseñen específicamente la FIFO MM→AXIS o ILA: son decisiones complementarias a la propuesta docente.

## 4. Alcance aprobado
- Arty Z7-10, parte `xc7z010clg400-1`, preset `digilentinc.com:arty-z7-10:part0:1.1`. Verificar identidad del objetivo antes de programar.
- Vivado y Xilinx SDK/XSCT 2018.3, ModelSim Intel FPGA Starter Edition 2020.1, VHDL-93 y PowerShell nativo de Windows. C standalone para `ps7_cortexa9_0`.
- PS7 5.5, GP0, AXI Interconnect 2.1, Processor System Reset 5.0, AXI FIFO MM S 4.2, IP propio `axis_to_spi` e ILA 6.2.
- UART0 PS, MIO 14–15, 115200 baud, 8N1, recepción por polling. Aplicación con prueba automática de arranque y menú interactivo.
- Un solo reloj PL de 100 MHz. `HALF_PERIOD_CYCLES=100` conserva 500 kHz. SCLK es una salida de datos del maestro en el dominio PL.
- SPI modo 0, MSB primero, 8 bits, CS activo bajo por byte, MISO fijo a cero y RX sin uso. El ILA observa las salidas digitales internas.
- Quedan fuera DMA, periférico UART personalizado, interrupciones, SPI Slave, retorno al PS, Linux, RTOS y persistencia en QSPI o SD.

## 5. Arquitectura física y funcional
```mermaid
flowchart TD
 subgraph PS[PS Zynq]
 CPU[Cortex-A9: C standalone]
 UART[PS UART0]
 UART --> CPU
 end
 subgraph PL[PL 100 MHz]
 IC[AXI Interconnect]
 FIFO[AXI4-Stream FIFO MM: axi_fifo_mm_s]
 subgraph IP[IP propio axis_to_spi]
 AD[axis_adapter: registro + FSM]
 SPI[spi_master original]
 AD -->|TX + START| SPI
 SPI -->|BUSY + DONE| AD
 end
 ILA[ILA: probes AXIS y SPI]
 RST[Processor System Reset]
 IC --> FIFO
 FIFO -->|AXIS 32 bits| AD
 SPI -->|MOSI SCLK CS_n| ILA
 FIFO -.->|Handshake| ILA
 RST -.-> IP
 end
 CPU -->|M_AXI_GP0 memory mapped| IC
 Terminal[Terminal 115200 8N1] <-->|USB-UART| UART
 ILA -->|JTAG captura| PC[Vivado Hardware Manager]
```
El ILA observa en paralelo. El Cortex-A9 escribe datos y longitud por AXI4-Lite en `axi_fifo_mm_s:4.2`. Usar TX data habilitado, RX y TX control deshabilitados, datos de 32 bits, store-and-forward y profundidad 512. El máximo del perfil es 2032 bytes de longitud FIFO. El menú usa hasta 128 bytes de longitud FIFO en un solo paquete.

## 6. Contrato de datos
Un beat AXIS completo de 32 bits equivale a una trama SPI de 8 bits. Usar `TDATA[7:0]` para el byte, con `TDATA[31:8]` reservados y escritos en cero. Para N bytes se escriben N palabras y se publica `TLR=4*N`. Un byte hex usa una palabra y TLR=4. Cada lote delimita su último beat con TLAST, independiente del CS de cada trama. El perfil FIFO confirmado expone TDATA, TVALID, TREADY y TLAST. Las palabras del contrato siempre son completas y el perfil no expone TKEEP, TSTRB, TID, TDEST ni TUSER.

El lote automático es `A5 3C 42 96`, cuatro palabras y TLR=16. La inversión de orden de bits convertiría el último byte en `69`, lo que permite verificar MSB primero tanto en simulación como en ILA.

## 7. Interfaces RTL exactas propuestas
`axis_adapter.vhd` recibe `aclk`, `aresetn`, `s_axis_tdata(31 downto 0)`, `s_axis_tvalid`, `s_axis_tlast`, `spi_busy` y `spi_done`. Salidas `s_axis_tready`, `spi_tx_data(7 downto 0)` y `spi_start`. TLAST no controla CS. En VHDL-93 usar señal interna para poder consultar TREADY.

`axis_to_spi.vhd` expone `s_axis_aclk`, `s_axis_aresetn`, `s_axis_tdata[31:0]`, `s_axis_tvalid`, `s_axis_tready` y `s_axis_tlast`. Salidas `spi_sclk`, `spi_mosi`, `spi_cs_n`, `dbg_start`, `dbg_busy` y `dbg_done`. Generic `HALF_PERIOD_CYCLES : integer := 100`. Instanciar adaptador y maestro con MISO fijo a cero y `rx_data` abierto. Asociar `S_AXIS` esclava de 4 bytes a reloj y reset en IP Packager. Usar VLNV `mys.local:user:axis_to_spi:1.0`.

FSM del adaptador:
- IDLE: ready_i=1 únicamente fuera de reset y con spi_busy=0; aceptar en flanco ascendente con TVALID=1 y ready_i=1. Capturar TDATA(7:0), transitar a START_SPI.
- START_SPI: salida spi_start=1 durante exactamente un ciclo, ready_i=0. En siguiente flanco el maestro captura el dato previamente registrado; transitar a WAIT_SPI.
- WAIT_SPI: spi_start=0, ready_i=0 hasta observar spi_done=1; volver a IDLE. No anticipar la aceptación usando solo busy: existe un ciclo de arranque. No perder el pulso done de un ciclo.
- Reset activo bajo: en flanco resetear estado a IDLE y dato a cero, forzar ready/start bajos mientras reset activo; invertir polaridad para rst síncrono activo alto del maestro. Reset común de FIFO, adaptador y maestro; una transferencia interrumpida se aborta, no se reintenta automáticamente. Tras reset no emitir trama espontánea. El emisor conserva TVALID/TDATA/TLAST mientras espera TREADY; el receptor no depende de TVALID para ofrecer ready.
- Invariante: exactamente una trama SPI completa por handshake válido salvo reset; mismo orden, sin pérdida ni duplicación; solo un byte en vuelo.

## 8. Reutilización auditada del SPI
Rutas canónicas bajo el proyecto externo CLP_TP_FINAL:
- `CLP_TP_FINAL/rtl/spi_master.vhd` SHA256 `7c243fc5073a66f177120f787a85ee6ae8dec3156bd61de1214b53c5e15ba7cf`.
- `CLP_TP_FINAL/tb/tb_spi_master.vhd` SHA256 `4f83f9dbff978370e4aded74506b83f756c03ed24aa3abeb22699029954907ab`.
Ambos coinciden byte a byte con `CLP_TP_FINAL/Entrega_CLP/SPI_FPGA_Codigo_Fuente/rtl/spi_master.vhd` y el TB equivalente. No extraer desde `build/`. El maestro importa ieee.std_logic_1164 y numeric_std; no depende de spi_demo_pkg. Puertos reales: clk, rst, start; tx_data[7:0]; spi_miso; spi_sclk, spi_mosi, spi_cs_n; rx_data[7:0]; busy, done. Generic original HALF_PERIOD_CYCLES=125, rango 2..65535; no modificar fuente para cambiarlo. El maestro detecta flanco de START; mientras ocupado descarta nuevos flancos. Estados IDLE, TRANSFER, CS_HOLD. TB original usa T=8 ns, D=125 por defecto, FULL_SUITE y WRONG_EXPECTED; mantenerlo como regresión original. Nuevos TB integrados usarán T=10 ns, D=100 para configuración final (pueden añadir caso rápido D=2).

Timing exacto verificado del RTL: si n0 acepta START, CS cae y MOSI presenta bit7; primera subida SCLK n0+D; última subida n0+15D; última bajada n0+16D; CS sube y DONE pulsa en n0+17D. A 100 MHz D=100: semiperíodo 1 us, SCLK 500 kHz, ocho pulsos en 16 us, CS activo 17 us = 1700 ciclos de reloj. En reposo SCLK=0, CS=1. No cambiar CS hold para ajustarlo a un dibujo conceptual.

## 9. Software C bare-metal
Crear el BSP standalone con el HDF generado y compilar para `ps7_cortexa9_0` con el linker DDR de la plataforma. Obtener IDs y macros de `xparameters.h` y verificar las firmas en el BSP real. La búsqueda de configuración FIFO local se llama `XLlFfio_LookupConfig`. Inicializar plataforma, FIFO y UART0. Usar polling de FIFO con esperas acotadas para vacancia de N palabras y finalización TX, comprobación de errores y limpieza de eventos. Escribir todas las palabras antes de publicar TLR. El mensaje de consola debe identificar la finalización de transferencia AXIS/FIFO. La finalización física se acredita con ILA.

Ejecutar una sola vez el lote automático al arrancar. Después mostrar este menú en la UART PS a 115200 8N1 y esperar entrada por polling.

```text
AXIS TO SPI - FINAL PROJECT

1. Run automatic transmission test
2. Send hexadecimal byte
3. Send ASCII string
```

La opción 1 repite el lote bajo demanda. La opción 2 valida exactamente dos dígitos hexadecimales. La opción 3 admite una cadena ASCII de hasta 32 caracteres y transmite sus bytes en orden. Manejar CR/LF de forma predecible y rechazar entradas inválidas sin enviar tramas. Durante el menú solo se transmite por petición. SDK puede devolver 0 tras ciertos errores. Exigir marcador final, logs de build y ELF recién generado con cabecera y símbolos verificados.

## 10. Integración Vivado y automatización
Crear el proyecto reproducible en `build/`. Aprovisionar el preset Digilent de Arty Z7-10 desde `d8d43ed9f3f7e367ee3de82782ed601d88305677`, verificar los tres hashes registrados y configurar `board.repoPaths` solo en la sesión Tcl. Aplicar el preset para DDR, FIXED_IO y UART0. Habilitar GP0 y FCLK0 a 100 MHz. Distribuir reloj y reset mediante el PS7 y Processor System Reset, con reset activo bajo para los periféricos y sincronizado al reloj PL.

Empaquetar el IP con `S_AXIS` esclava de 4 bytes, reloj/reset asociados, y señales de depuración explícitas. Conectar GP0 por AXI Interconnect al S_AXI de la FIFO, asignar una dirección y validar el mapa. Verificar todas las conexiones y generar wrapper, síntesis, implementación, reports de timing/utilización/DRC, bitstream, LTX y HDF asociado. Para la sintaxis 2018.3 ver [flujo de herramientas de fase 0](results/toolchain_workflow.md) y [fuentes y hashes del preset](results/evidence/vivado/board_sources.txt).

## 11. ILA y captura
Usar probes nativas con el reloj común de 100 MHz. Observar TDATA completo, TVALID, TREADY, TLAST, CS_n, SCLK, MOSI, START, BUSY y DONE, 41 bits en total. Preferir 8192 muestras si los recursos y el timing de la implementación lo permiten. Para el lote automático usar pretrigger aproximado de 256 muestras y disparar con el primer handshake de TDATA=`0x000000A5`. Cuatro tramas ocupan 6809 ciclos cuando los siguientes beats están disponibles. Para una sola trama disparar con CS_n descendente. Si quedan 4096 muestras, repetir capturas de segmentos que incluyan tramas completas.

Armar ILA antes de arrancar el ELF para el lote de arranque. Desde el menú armar antes de enviar `96` por opción 2 y `HELLO` por opción 3. HELLO debe decodificarse como `48 45 4C 4C 4F`. Cinco tramas consecutivas requieren aproximadamente 8512 muestras aun sin pretrigger. Con 8192, disparar el primer segmento por handshake de `48` y el segundo por `4F`, armando antes de cada envío. Con 4096, disparar en `48` para los dos primeros bytes. Disparar en `4F` con aproximadamente 3500 muestras previas para los dos `4C` y luego con 256 muestras previas para la última trama completa.

Guardar capturas reales, archivo ILA o CSV cuando sea práctico, log UART, placa/fecha y hashes asociados de `.bit`, `.ltx` y `.elf`. Verificar por decodificación de MOSI en ocho flancos ascendentes con CS bajo, orden de bytes, setup/hold de CS y frecuencia nominal. La evidencia corresponde al flujo digital interno.

## 12. Validación y criterios de aceptación
| ID | Caso | Resultado obligatorio |
|---|---|---|
| S1 | TB original maestro | Suite original PASS y fallo deliberado reconocido con código no cero mediante WRONG_EXPECTED. Conservar logs, transcripciones, WLF y parámetros. |
| S2 | Adaptador sin TVALID, reset | Sin START, READY correcto, dato reset |
| S3 | Handshake de una palabra | Captura lane bajo, un START de un ciclo, dato estable antes del flanco de inicio |
| S4 | Backpressure | TVALID y dato mantenidos por emisor mientras TREADY=0, sin aceptación espuria; segundo beat solo tras DONE |
| S5 | Reset durante WAIT y retorno | Aborto, CS alto y SCLK bajo tras reset; nueva transferencia válida sin restos |
| S6 | IP completo, patrones A5,3C,42,96,00,FF | Scoreboard reconstruye MOSI en ocho flancos ascendentes, verifica ocho bajadas por CS y conserva conteo y orden. El caso 96 distingue el orden MSB. |
| S7 | IP completo, beats consecutivos, TLAST 0/1 | Una trama por handshake, cero pérdida/duplicación; TLAST no cambia CS |
| S8 | Timing real RTL a 100 MHz | Semiperíodo 100 ciclos, CS activo 1700 ciclos; mantener setup/hold |
| S9 | Reset integrado durante trama | Trama abortada explícitamente, no contar como completa; recuperar con nuevo dato |
| B1 | BD validado | Sin interfaces requeridas abiertas; reloj/reset y mapa correctos |
| B2 | Síntesis e implementación | Runs finalizados, sin errores, DRC sin errores, timing cumplido (WNS/WHS no negativos, revisar unconstrained paths) |
| B3 | Artefactos | bit, HDF, LTX, report_utilization, report_timing_summary, report_drc verificables |
| C1 | SDK | Startup y menú UART compilados con BSP generado. Revisar logs, marcador final y ELF nuevo para ARM con símbolos pertinentes. |
| H1 | FPGA | Arty Z7-10 identificada y programada por JTAG volátil. ELF en Cortex-A9. ILA de A5 3C 42 96, hex 96 y ASCII HELLO. Verificar UART, bytes y orden, ocho pulsos por frame, CS y 500 kHz. |
| D1 | Entrega | PDF, HDL propio, C, TB, scripts, guía de reproducción y presentación de 10 min con evidencia real. Bit, HDF, ELF y LTX locales separados. |

TBs autoevaluables con assertions y watchdog finito, no solo mirar ondas. ModelSim debe devolver código distinto de cero si falla; verificar con caso negativo deliberado controlado, no incorporar error al RTL final. Generar scripts `.do` para batch y GUI, wave groups, logs y WLF; no requerir librerías Xilinx para TB RTL. Capturas de simulación mediante GUI o representación exportada de datos reales claramente etiquetada. No declarar PASS solo por exit code si faltan aserciones o marcador final. Guardar reportes de utilización del diseño completo (LUT, FF, BRAM, DSP y porcentaje) y, si disponible, jerarquía IP/ILA para separar sobrecoste debug. No inventar números.

## 13. Estructura y entregables
```
ClasesMicroArquitectura/      # originales, solo lectura
rtl/spi_master.vhd           # copia exacta
rtl/axis_adapter.vhd
rtl/axis_to_spi.vhd
tb/tb_spi_master.vhd         # copia exacta
tb/tb_axis_adapter.vhd
tb/tb_axis_to_spi.vhd
software/main.c
software/spi_axis.c
software/spi_axis.h
scripts/modelsim/Test-ModelSim.ps1
scripts/modelsim/wave_*.do
scripts/vivado/create_project.tcl
scripts/vivado/package_ip.tcl
scripts/vivado/create_bd.tcl
scripts/vivado/build_bitstream.tcl
scripts/sdk/build_software.tcl
scripts/hardware/             # JTAG/ILA si soportado localmente
build/                        # generado, ignorado por git
results/                      # logs, reportes y evidencias reales seleccionadas
docs/Informe_TP_Final.pdf
docs/Presentacion.pdf o pptx
README.md
AGENTS.md
```
Los espacios de indentación del árbol son ilustrativos. Documentar comandos reales desde raíz, versiones, requisitos y cómo repetir desde checkout limpio. Informe académico: objetivo, arquitectura y autoría, AXIS/FSM/SPI, C, simulaciones individuales/integrada, implementación y recursos reales, captura física y conclusiones/limitaciones. Presentación: 1 min objetivo, 2 min arquitectura, 2 min protocolo/FSM, 2 min simulaciones, 2 min demostración ILA, 1 min resultados. Preparar explicación oral de diferencia AXI-Lite/AXIS, por qué FIFO, por qué backpressure, reset y muestreo. El alumno debe comprender y defender el trabajo.

## 14. Secuencia de ejecución local y gates
El alumno aprobó el alcance y autorizó la ejecución completa el 5 de diciembre de 2026. Cada fase requiere que se cumpla el gate anterior. Mantener evidencia persistente bajo `results/` y generados fuera del paquete académico de fuentes.

| Fase | Entrada | Salida y evidencia |
|---|---|---|
| 0. Exploración | Fuentes originales y herramientas locales | Cinco informes históricos y comprobaciones de entorno, CLP, FIFO, SDK y Vivado. |
| 1. RTL | Especificación 2.0 y fuentes CLP con hashes comprobados | S1–S9, TB original intacto y nuevos TB aprobados. Fallo deliberado con código distinto de cero. Logs, transcripciones y WLF persistentes. |
| 2. Vivado | Gate de RTL y preset con hashes comprobados | B1–B3, BD válido, síntesis/implementación, timing, DRC y utilización revisados, bit/LTX/HDF. |
| 3. C | HDF del gate anterior y SDK local | C1, app automática e interactiva compilada para Cortex-A9, BSP real y ELF nuevo validado. |
| 4. Placa | Artefactos de los gates B3/C1 y objetivo Arty Z7-10 identificado | H1, programar FPGA por JTAG volátil, inicializar o resetear PS según necesidad, armar ILA y ejecutar ELF. Capturas de A5 3C 42 96, hex 96 y ASCII HELLO, con UART registrado. Identificar el puerto COM de la placa. |
| 5. Entrega | Simulaciones, informes de build y evidencia física reales | D1, PDF académico, presentación de diez minutos, fuentes/tb/scripts y guía de reproducción. Artefactos bit/ELF/HDF/LTX para uso local por separado. |

En caso de fallo, conservar diagnóstico, corregir dentro del alcance y repetir la verificación que corresponda. Si la identidad del objetivo difiere, detener antes de programarlo. QSPI y SD quedan intactas. Registrar comandos, versiones, stdout/stderr, códigos de salida y artefactos.

## 15. Pendientes y registro del alcance
La instalación confirmada de ModelSim es 2020.1. El alcance aprobado incluye UART0 bidireccional por polling, paquetes de palabras completas, patrón `A5 3C 42 96` y ejecución de fases 1–5. El informe de disposición de fase 0 y sus registros describen el estado de la exploración al 2 de diciembre. Las decisiones aprobadas posteriormente están recogidas en esta especificación y en el [plan de implementación](results/implementation_plan.md).

Quedan por medir recursos y timing del diseño completo, aplicar el BSP generado, comprobar identidad del objetivo JTAG y ejecutar las pruebas reales. Registrar el vínculo con el trabajo final de carrera o el consenso docente sobre alternativa, la aceptación docente de reutilización CLP y la fecha exacta de presentación cuando estén confirmados.

## 16. Referencias externas verificadas durante diseño
- Arm IHI 0051A, AMBA AXI4-Stream, sección handshake: https://documentation-service.arm.com/static/60d5e2510320e92fa40b4788 — reglas de aceptación y estabilidad.
- AMD UG1118 2018.3: https://docs.amd.com/v/u/2018.3-English/ug1118-vivado-creating-packaging-custom-ip — IP Packager.
- AMD UG908 2018.3: https://docs.amd.com/v/u/2018.3-English/ug908-vivado-programming-debugging — ILA/JTAG.
- AMD PG080: https://docs.amd.com/r/en-US/axi_fifo_mm_s/Core-Overview — función MM→AXIS; página actual es 4.3, NO prueba propiedades de versión 2018.3. Consultar product guide local de la versión instalada.
- PG080 4.2 documenta el perfil local TX y su registro de longitud. [Guía de producto](https://docs.amd.com/api/khub/documents/yY1YEOorubpU37Urif01_Q/content#page=28).
- UG1208 XSCT 2018.3: https://docs.amd.com/api/khub/documents/6fJtIUigkHjy5p9acOJBTQ/content — createhw con HDF, createapp y projects -build.

La especificación fija requisitos y gates. Los resultados de cada fase se registran bajo `results/`.
