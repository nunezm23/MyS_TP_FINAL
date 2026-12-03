# Trabajo práctico final — Microarquitecturas y Softcores
## Especificación técnica y transferencia a Codex local
**Versión 1.0 | 2 de diciembre de 2026 | Estado: diseño definido, implementación y validación pendientes**

## 1. Objetivo y autoridad de requisitos
Diseñar, simular, implementar y validar un IP Core propio AXI4-Stream → SPI en Arty Z7-10, alimentado por una aplicación C bare-metal ejecutada en Cortex-A9. Observar MOSI, SCLK y CS_n con ILA. Reutilizar el maestro SPI propio entregado en Circuitos Lógicos Programables (CLP). El profesor propuso AXIS de entrada, SPI de salida e ILA; UART interactiva y retorno mediante esclavo son ampliaciones, no requisitos base. El PDF del TP prevalece sobre interpretaciones conversacionales. El objetivo es un trabajo pequeño, comprensible y reproducible, no una plataforma de producción.

Fuentes locales que el alumno debe colocar en `references/` sin modificar: `Trabajo_práctico_final_MyS(1).pdf` (o nombre original equivalente), `ClasesMicroArquitectura(1).zip`, `CLP_TP_FINAL.zip`. Los dos primeros fueron revisados; también se inspeccionaron los módulos SPI originales del tercero. Confirmar la disponibilidad de las tres fuentes al iniciar. El consentimiento docente sobre el tema está respaldado por la conversación aportada por el alumno; la relación concreta con el trabajo final de carrera y aceptación de reutilización deben registrarse sin inventarlas. Si no existe relación directa, documentar que se trata de una alternativa propuesta al docente según el propio enunciado y obtener confirmación del alumno.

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

Entregables del PDF: informe PDF, HDL implementado (sin fuentes generadas por herramientas), C, presentación. Entregar bit/ELF/LTX opcionalmente en paquete de demostración separado, no mezclarlos con código fuente. Los resultados no existen todavía.

## 3. Alineación con el material docente
Se extrajeron los 21 PDF del ZIP de clases. Referencias concretas para el agente:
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

## 4. Alcance congelado
- Una placa Arty Z7-10, parte esperada xc7z010clg400-1 (verificar preset y dispositivo localmente).
- Vivado 2018.3, ModelSim 2020.3, Xilinx SDK/XSCT 2018.3, standalone para ps7_cortexa9_0. No Vitis ni XSA.
- VHDL-93 compatible (usar VHDL-2008 solo si el TB original lo requiere, documentar flags); C portable para BSP 2018.3.
- Un IP propio empaquetado: `axis_to_spi`, con receptor AXIS y maestro SPI existente. No SPI Slave, retorno al PS, UART interactiva, DMA, interrupciones, FIFO propia, Linux, modo SPI dinámico, interfaz gráfica, almacenamiento persistente, hardware externo ni cambios al proyecto CLP.
- UART PS opcional SOLO como consola de diagnóstico de salida si el preset/BSP lo permite; no es fuente de datos, no es criterio obligatorio. JTAG es la vía de programación y observación.
- Usar un único dominio de reloj PL a 100 MHz como lab2. Conservar SPI a 500 kHz cambiando exclusivamente el generic HALF_PERIOD_CYCLES a 100. Si el preset no permite 100 MHz, detener y justificar cualquier desviación. No crear reloj SPI como clock interno de lógica.
- SPI modo 0, MSB primero, 8 bits, CS activo bajo por byte, MISO fijo 0, RX sin uso. No conectar señales SPI a pines externos en el proyecto base; ILA prueba la salida interna digital, no la integridad eléctrica externa.

## 5. Arquitectura física y funcional
```mermaid
flowchart TD
 subgraph PS[PS Zynq]
 CPU[Cortex-A9: C standalone]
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
 ILA -->|JTAG captura| PC[Vivado Hardware Manager]
```
El ILA es observador paralelo y no un receptor SPI. El Cortex-A9 no genera AXIS directamente: escribe datos y longitud en la FIFO mapeada en memoria. No confundir `axi_fifo_mm_s` con `axis_data_fifo` (esta última no tiene interfaz MM para el procesador). Usar FIFO con TX data habilitado, RX y TX control stream deshabilitados si la versión local lo permite, AXI4-Lite MM 32 bits, store-and-forward, sin IRQ, profundidad estándar pequeña compatible. Si hay sidebands obligatorias, conectarlas explícitamente. No conectar interfaces activas a señales flotantes. Revisar configuración real 2018.3 y registrar VLNV/propiedades/pines antes de generar Tcl definitivo.

## 6. Contrato de datos
Cada beat AXIS de 32 bits codifica exactamente un byte SPI en bits 7:0; bits 31:8 son padding cero generado por C, sin significado. No serializar los 32 bits. Para evitar depender de la longitud mínima de paquetes de la versión de FIFO, el software base usa un paquete de cuatro palabras de 32 bits = 16 bytes MM/AXIS por lote, que produce cuatro tramas SPI de un byte. No se trata de una trama SPI de 16 bytes. Patrón: 0xA5, 0x3C, 0x42, 0x81 (incluye patrones no simétricos para comprobar orden MSB). TLAST=1 en el cuarto beat; no determina CS, cada beat genera su propia trama. TKEEP=1111 y TSTRB=1111 si están presentes. El contrato excluye beats parciales y otros metadatos; no implementar parser de paquetes. Si se exponen TKEEP/TSTRB, documentar que todos los lanes son válidos y el IP solo interpreta el lane bajo. Si aparecen otros sidebands, verificar valores constantes/no utilizados compatibles con el estándar y registrar decisión. No descartar datos válidos silenciosamente dentro del contrato.

## 7. Interfaces RTL exactas propuestas
`axis_adapter.vhd`: entradas `aclk`, `aresetn`, `s_axis_tdata(31 downto 0)`, `s_axis_tvalid`, `s_axis_tlast`, `spi_busy`, `spi_done`; salida `s_axis_tready`, `spi_tx_data(7 downto 0)`, `spi_start`. TKEEP/TSTRB entradas de 4 bits si el catálogo local las expone; fijar el contrato antes de codificar, no depender de inferencias del packager. TLAST se acepta pero no afecta a CS. VHDL-93: usar señal interna ready_i en lugar de leer un puerto out.

`axis_to_spi.vhd`: top empaquetado con `s_axis_aclk`, `s_axis_aresetn`, `s_axis_tdata[31:0]`, `s_axis_tvalid`, `s_axis_tready`, `s_axis_tlast`, sidebands según exploración; salidas `spi_sclk`, `spi_mosi`, `spi_cs_n`. Generic `HALF_PERIOD_CYCLES : integer := 100`. Instanciar adaptador y SPI; MISO => '0', rx_data => open. Para depuración, exponer `dbg_busy`, `dbg_done` si se desean probes explícitas; no modificar interfaz del maestro. Asociar S_AXIS a clock/reset en IP Packager y comprobar que Vivado muestra interfaz AXIS slave con 4 bytes por beat. Definir VLNV propio, por ejemplo `mys.local:user:axis_to_spi:1.0`.

FSM del adaptador:
- IDLE: ready_i=1 únicamente fuera de reset y con spi_busy=0; aceptar en flanco ascendente con TVALID=1 y ready_i=1. Capturar TDATA(7:0), transitar a START_SPI.
- START_SPI: salida spi_start=1 durante exactamente un ciclo, ready_i=0. En siguiente flanco el maestro captura el dato previamente registrado; transitar a WAIT_SPI.
- WAIT_SPI: spi_start=0, ready_i=0 hasta observar spi_done=1; volver a IDLE. No anticipar la aceptación usando solo busy: existe un ciclo de arranque. No perder el pulso done de un ciclo.
- Reset activo bajo: en flanco resetear estado a IDLE y dato a cero, forzar ready/start bajos mientras reset activo; invertir polaridad para rst síncrono activo alto del maestro. Reset común de FIFO, adaptador y maestro; una transferencia interrumpida se aborta, no se reintenta automáticamente. Tras reset no emitir trama espontánea. El emisor conserva TVALID/TDATA/TLAST mientras espera TREADY; el receptor no depende de TVALID para ofrecer ready.
- Invariante: exactamente una trama SPI completa por handshake válido salvo reset; mismo orden, sin pérdida ni duplicación; solo un byte en vuelo.

## 8. Reutilización auditada del SPI
Rutas canónicas dentro de CLP_TP_FINAL.zip:
- `CLP_TP_FINAL/rtl/spi_master.vhd` SHA256 `7c243fc5073a66f177120f787a85ee6ae8dec3156bd61de1214b53c5e15ba7cf`.
- `CLP_TP_FINAL/tb/tb_spi_master.vhd` SHA256 `4f83f9dbff978370e4aded74506b83f756c03ed24aa3abeb22699029954907ab`.
Ambos coinciden byte a byte con `CLP_TP_FINAL/Entrega_CLP/SPI_FPGA_Codigo_Fuente/rtl/spi_master.vhd` y el TB equivalente. No extraer desde `build/`. El maestro importa ieee.std_logic_1164 y numeric_std; no depende de spi_demo_pkg. Puertos reales: clk, rst, start; tx_data[7:0]; spi_miso; spi_sclk, spi_mosi, spi_cs_n; rx_data[7:0]; busy, done. Generic original HALF_PERIOD_CYCLES=125, rango 2..65535; no modificar fuente para cambiarlo. El maestro detecta flanco de START; mientras ocupado descarta nuevos flancos. Estados IDLE, TRANSFER, CS_HOLD. TB original usa T=8 ns, D=125 por defecto, FULL_SUITE y WRONG_EXPECTED; mantenerlo como regresión original. Nuevos TB integrados usarán T=10 ns, D=100 para configuración final (pueden añadir caso rápido D=2).

Timing exacto verificado del RTL: si n0 acepta START, CS cae y MOSI presenta bit7; primera subida SCLK n0+D; última subida n0+15D; última bajada n0+16D; CS sube y DONE pulsa en n0+17D. A 100 MHz D=100: semiperíodo 1 us, SCLK 500 kHz, ocho pulsos en 16 us, CS activo 17 us = 1700 ciclos de reloj. En reposo SCLK=0, CS=1. No cambiar CS hold para ajustarlo a un dibujo conceptual.

## 9. Software C bare-metal
Crear `main.c`, `spi_axis.c`, `spi_axis.h`. Usar driver `XLlFifo` del BSP instalado (no descargar versión moderna). Explorar `xllfifo.h`, `xllfifo.c`, ejemplos y xparameters.h generados para confirmar API, identificador y lookup/init correctos. Usar macros generadas, no dirección absoluta. Deshabilitar interrupciones del FIFO y limpiar estado inicial según driver. Verificar disponibilidad de cuatro palabras con polling acotado por timeout. Para cada lote escribir cuatro palabras con TxPutWord y después iTxSetLen(...,16); no escribir datos de lotes distintos sin publicar longitud. Esperar TX completion FIFO y comprobar errores según driver; limpiar eventos correspondientes. TX completion solo significa entrega a AXIS, no necesariamente fin de última trama SPI; no imprimir SPI PASS desde C sin evidencia ILA. Esperar intervalo aproximado de 1 s entre lotes usando BSP, o dejar aplicación detenida para disparar manualmente en depurador. Registrar error y detener si timeout; no bucles infinitos de espera salvo bucle principal de demostración. Diagnóstico UART salida opcional con `xil_printf`. El patrón debe repetirse para facilitar captura ILA. No usar interrupciones ni OS. Compilar para ps7_cortexa9_0 con SDK/XSCT 2018.3, BSP standalone y linker DDR generado; verificar ELF y símbolos.

## 10. Integración Vivado y automatización
Crear proyecto independiente, `build/` para salidas. Descubrir instalación y board preset compatible; usar Lab1 para DDR/FIXED_IO, preservar configuración de DDR real. Lab2: habilitar GP0, FCLK_CLK0=100 MHz, FCLK_RESET0_N. Conectar GP0 por AXI Interconnect a FIFO S_AXI, asignar dirección con Address Editor/Tcl; no fijar dirección en C. Processor System Reset: usar reloj FCLK_CLK0, configurar polaridad del reset PS activo bajo de acuerdo con propiedades reales, conectar locked conforme al flujo de Vivado, reset interconnect y peripheral adecuados; verificar reset sincronizado. Conectar todo el dominio AXI, FIFO, IP e ILA al mismo reloj. Empaquetar VHDL mediante ipx, actualizar catálogo, instanciar VLNV, validar BD y generar wrapper. Usar FIFO MM y no DMA. Exportar hardware HDF con bitstream mediante comando soportado 2018.3 (investigar `write_hwdef`, `write_sysdef` o flujo export hardware real; no inventar flags). Crear workspace SDK mediante XSCT `setws`, `createhw -hwspec`, `createapp -proc ps7_cortexa9_0 -os standalone`, `importsources`, `projects -build` según help local. Si SDK no está instalado, informar bloqueo sin sustituir por Vitis. Scripts parametrizados por ruta, ejecutables con espacios, sin paths absolutos hardcodeados, sin borrar proyectos ajenos.

## 11. ILA y captura
ILA genérico con probes nativas, reloj 100 MHz. Probes mínimos: CS_n, SCLK, MOSI, TVALID, TREADY, TDATA[7:0] (o todo TDATA si simplifica), TLAST; opcionales BUSY/DONE. 4096 muestras iniciales, trigger flanco descendente CS_n, posición aproximada 256 para ver pretrigger y trama completa de 1700 ciclos. Para una captura de las cuatro tramas seguidas usar 8192 o 16384 con posición cercana al inicio (unas 6800 muestras más gaps; verificar recursos). Si 8192 no cabe, capturar cada trama por separado o reducir profundidad manteniendo evidencia de 8 pulsos completos. No aumentar frecuencia SPI ni modificar RTL solo para ahorrar ILA sin documentar. Revisar uso de BRAM y timing. Guardar `.ltx` asociado al mismo `.bit`, capturas reales PNG y, si posible, CSV exportado de ILA. Disparar antes de ejecutar C o aprovechar repetición; no reprogramar mientras captura. Verificar visualmente y/o decodificar offline MOSI en ocho flancos ascendentes con CS bajo. Registrar placa, fecha, versión, patrón, bit/ELF/LTX y logs. La captura real no prueba un receptor externo.

## 12. Validación y criterios de aceptación
| ID | Caso | Resultado obligatorio |
|---|---|---|
| S1 | TB original maestro | Suite original PASS; conservar logs y parámetros |
| S2 | Adaptador sin TVALID, reset | Sin START, READY correcto, dato reset |
| S3 | Handshake de una palabra | Captura lane bajo, un START de un ciclo, dato estable antes del flanco de inicio |
| S4 | Backpressure | TVALID y dato mantenidos por emisor mientras TREADY=0, sin aceptación espuria; segundo beat solo tras DONE |
| S5 | Reset durante WAIT y retorno | Aborto, CS alto y SCLK bajo tras reset; nueva transferencia válida sin restos |
| S6 | IP completo, patrones A5,3C,42,81,00,FF | Scoreboard independiente reconstruye MOSI en flancos ascendentes; 8 subidas/bajadas por CS; orden, conteo y valores correctos |
| S7 | IP completo, beats consecutivos, TLAST 0/1 | Una trama por handshake, cero pérdida/duplicación; TLAST no cambia CS |
| S8 | Timing real RTL a 100 MHz | Semiperíodo 100 ciclos, CS activo 1700 ciclos; mantener setup/hold |
| S9 | Reset integrado durante trama | Trama abortada explícitamente, no contar como completa; recuperar con nuevo dato |
| B1 | BD validado | Sin interfaces requeridas abiertas; reloj/reset y mapa correctos |
| B2 | Síntesis e implementación | Runs finalizados, sin errores, DRC sin errores, timing cumplido (WNS/WHS no negativos, revisar unconstrained paths) |
| B3 | Artefactos | bit, HDF, LTX, report_utilization, report_timing_summary, report_drc verificables |
| C1 | SDK | C compilado y ELF real, warnings relevantes resueltos |
| H1 | FPGA | Programación JTAG y ejecución C real; ILA muestra patrón previsto y 8 flancos por byte |
| D1 | Entrega | PDF, HDL propio, C, presentación 10 min con resultados reales |

TBs autoevaluables con assertions y watchdog finito, no solo mirar ondas. ModelSim debe devolver código distinto de cero si falla; verificar con caso negativo deliberado controlado, no incorporar error al RTL final. Generar scripts `.do` para batch y GUI, wave groups, logs y WLF; no requerir librerías Xilinx para TB RTL. Capturas de simulación mediante GUI o representación exportada de datos reales claramente etiquetada. No declarar PASS solo por exit code si faltan aserciones o marcador final. Guardar reportes de utilización del diseño completo (LUT, FF, BRAM, DSP y porcentaje) y, si disponible, jerarquía IP/ILA para separar sobrecoste debug. No inventar números.

## 13. Estructura y entregables
```
references/                  # originales, solo lectura
rtl/spi_master.vhd           # copia exacta
rtl/axis_adapter.vhd
rtl/axis_to_spi.vhd
 tb/tb_spi_master.vhd        # copia exacta
 tb/tb_axis_adapter.vhd
 tb/tb_axis_to_spi.vhd
software/main.c
software/spi_axis.c
software/spi_axis.h
scripts/modelsim/run_all.do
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
0. Exploración sin editar: inventario OS/shell, rutas y versiones vivado/vsim/vcom/xsct, licencias, board files, disponibilidad de JTAG (solo detección); revisar PDFs/labs, extraer fuentes canónicas en temporal, verificar hashes, consultar catálogo y driver. Emitir `results/environment.md` con hechos, bloqueos y decisiones. No instalar ni actualizar herramientas sin autorización.
1. RTL y pruebas: copiar maestro/TB, ejecutar regresión, implementar adaptador e integración, ejecutar S1–S9. No avanzar si fallan.
2. IP/BD: empaquetar, crear proyecto y validar, revisar propiedades reales. Generar bit/HDF/LTX/reportes y comprobar B1–B3. No declarar cierre si timing falla.
3. C: crear BSP/ELF, compilar C1. Scripts reproducibles.
4. Hardware: requerir placa conectada y autorización del alumno antes de programar; no escribir flash no volátil. Inicializar PS según HDF/SDK (ps7_init/ps7_post_config cuando corresponda), descargar ELF, ejecutar y capturar ILA. Si no hay JTAG, marcar H1 pendiente y dar pasos exactos al alumno; nunca simular evidencia física.
5. Entrega: preparar PDF/presentación solo con resultados reales; si H1 pendiente marcar claramente limitación, no declarar proyecto completo. Separar fuentes de artefactos generados. Validar ZIP final y entregar instrucciones de defensa.

Comandos orientativos, adaptar a OS y ejecutables detectados: `vsim -c -do scripts/modelsim/run_all.do`, `vivado -mode batch -source scripts/vivado/create_project.tcl`, `xsct scripts/sdk/build_software.tcl`. En Windows usar ejecutable/batch correspondiente, rutas entrecomilladas. No usar comandos modernos de Vitis. Registrar stdout/stderr, exit codes y archivos resultantes.

## 15. Decisiones abiertas solo de entorno
No son preguntas de alcance: versión exacta de `axi_fifo_mm_s` y sidebands, VLNV de board preset local, rutas/licencias, versión de driver BSP, comandos HDF/XSCT disponibles, acceso JTAG y recursos ILA. Resolver por exploración local; no adivinar. Si incompatibilidad real impide FIFO estándar, proponer cambio acotado al alumno (puente MM→AXIS propio como último recurso, con TB y trazabilidad); no introducir DMA de forma unilateral. Si la placa no coincide, detener. El contrato, objetivos y alcance base permanecen fijados. El uso de 100 MHz sustituye la propuesta conversacional de 125 MHz para alinearse con lab2; el divisor se adapta sin modificar el maestro. El lote de cuatro beats sustituye el ejemplo de un beat por paquete para mayor compatibilidad con FIFO antiguas, conservando un byte SPI por beat. La fecha exacta de exposición y vínculo con carrera no fueron suministrados.

## 16. Referencias externas verificadas durante diseño
- Arm IHI 0051A, AMBA AXI4-Stream, sección handshake: https://documentation-service.arm.com/static/60d5e2510320e92fa40b4788 — reglas de aceptación y estabilidad.
- AMD UG1118 2018.3: https://docs.amd.com/v/u/2018.3-English/ug1118-vivado-creating-packaging-custom-ip — IP Packager.
- AMD UG908 2018.3: https://docs.amd.com/v/u/2018.3-English/ug908-vivado-programming-debugging — ILA/JTAG.
- AMD PG080: https://docs.amd.com/r/en-US/axi_fifo_mm_s/Core-Overview — función MM→AXIS; página actual es 4.3, NO prueba propiedades de versión 2018.3. Consultar product guide local de la versión instalada.
- PG080 histórico v3.00a: https://docs.amd.com/api/khub/documents/yqmwX2s~dkZIIJpVkGOKAg/content — orden datos/longitud y restricción histórica de tamaño mínimo, motivo para lote 16 bytes; no asumir que aplica a la versión local.
- UG1208 XSCT 2018.3: https://docs.amd.com/api/khub/documents/6fJtIUigkHjy5p9acOJBTQ/content — createhw con HDF, createapp y projects -build.

**Estado final de este documento:** especificación, no código implementado. No se han ejecutado Vivado, ModelSim, SDK ni hardware en esta sesión. Los resultados deben generarse en el equipo del alumno.
