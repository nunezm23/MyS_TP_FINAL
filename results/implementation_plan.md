# Plan de implementación y validación

Plan vigente desde el 5 de diciembre de 2026. El alumno aprobó las fases 1–5, incluida programación, reinicio y ejecución por JTAG volátil en la Arty Z7-10 identificada. La [especificación 2.0](../PROJECT_SPECIFICATION.md) fija el alcance y los criterios S, B, C, H y D. El [informe inicial](implementation_readiness.md) conserva las conclusiones de fase 0.

## Ajustes aprobados

| Área | Alcance vigente |
|---|---|
| Herramientas | Vivado y SDK 2018.3; ModelSim Intel FPGA Starter Edition 2020.1; VHDL-93; PowerShell nativo. |
| Hardware | PS7 5.5 para Cortex-A9, GP0, Interconnect 2.1, Processor System Reset 5.0, AXI FIFO MM S 4.2, `axis_to_spi`, SPI Master CLP, ILA 6.2 y PS UART0. PL a 100 MHz; SPI modo 0 a 500 kHz. |
| Datos | Un beat completo de 32 bits por trama SPI de 8 bits. Byte bajo, bits altos reservados a cero. TLAST marca fin de lote. TLR=4 por byte SPI, o 4×N por lote. |
| Aplicación | Lote `A5 3C 42 96` al iniciar una vez. Menú PS UART0 115200 8N1 por polling. Repetición a demanda, dos dígitos hexadecimales o cadena ASCII de hasta 32 caracteres. |
| Evidencia | Logs, transcripciones y WLF de simulación en el proyecto. Informes y artefactos Vivado/SDK con versiones y hashes. Capturas ILA reales y logs UART de los tres casos de placa. |

## Fases secuenciales

| Fase | Condición de entrada | Acciones | Gate y evidencia |
|---|---|---|---|
| 1. RTL | Especificación aprobada y originales CLP disponibles | Comprobar hashes y copiar maestro/TB intactos. Implementar adaptador de tres estados y wrapper VHDL-93. Ejecutar original, adaptador y sistema RTL integrado con ModelSim. | S1–S9. Conservar logs, transcripciones, WLF y parámetros, junto con caso negativo con código no cero. Demostrar un frame por handshake aceptado, orden MSB con 96 y comportamiento de reset. |
| 2. Vivado | Gate RTL aprobado | Aprovisionar preset Digilent del commit documentado y comprobar hashes. Empaquetar IP propio, construir BD, generar síntesis/implementación e informes. Preferir ILA de 8192 muestras. | B1–B3. BD válido, informes de utilización, timing y DRC. Publicar `system.bit`, `system.ltx`, `system.hdf` y `ps7_init.tcl` de la compilación en `build/vivado/latest/`. Usar 4096 con capturas segmentadas si 8192 impide cumplir recursos o timing. |
| 3. Aplicación | HDF real exportado por Vivado | Generar BSP standalone y linker, verificar IDs y API en headers, implementar prueba de arranque y menú. Compilar y enlazar por XSCT. | C1. Logs reales y marcador final de éxito, ELF nuevo ARM, cabecera y símbolos verificados. La finalización de FIFO se identifica como tal en consola. |
| 4. FPGA y UART | Gates B3/C1, placa identificada, JTAG y COM disponibles | Programar bit volátil, inicializar PS, asociar LTX, armar ILA y ejecutar ELF. Abrir UART y comprobar arranque, byte hex y cadena ASCII. Rearmar antes de cada envío. | H1. UART e ILA de `A5 3C 42 96`, `96` y `48 45 4C 4C 4F`. Comprobar bytes, orden, 8 pulsos por frame, CS, frecuencia y ausencia de tramas de relleno. Conservar evidencia y hashes bit/ELF/LTX. |
| 5. Entrega | Evidencia de simulación, implementación y H1 | Preparar PDF académico y presentación de diez minutos. Preparar paquete de fuentes y procedimiento reproducible. | D1. PDF, VHDL, C, TB, scripts, guía y presentación. Mantener separados los artefactos locales de demostración. |

## Capturas de placa

- **Arranque automático.** Armar antes de ejecutar ELF y usar el primer handshake de A5 como trigger para 8192 muestras. Con 4096 capturar los pares A5/3C y 42/96. La opción 1 permite repetir el mismo lote y facilita verificar segmentos.
- **Hex 96.** Armar antes de enviar los dos dígitos a la opción 2. Usar CS descendente y comprobar una única trama completa con `10010110` en orden temporal. Revisar que el resto de la ventana no muestre tramas adicionales.
- **ASCII HELLO.** La secuencia de cinco tramas ocupa aproximadamente 8512 muestras a 100 MHz. Con 8192, tomar un segmento desde el handshake de `48` con los primeros cuatro bytes y otro desde el de `4F`. Con 4096, disparar en `48` para los primeros dos bytes. Disparar en `4F` con 3500 muestras previas para los dos `4C` y con 256 para el último byte. Armar antes de cada envío y asociar UART e ILA a la misma prueba.
- Mantener logs de sesión, artefactos y exportaciones de ILA. Decodificar de forma visual o con un script pequeño muestreando MOSI en los flancos ascendentes con CS bajo.

Si falla un gate, registrar el fallo y repetir la prueba después de la corrección. Cualquier informe de cierre debe apoyarse en la evidencia generada por los pasos reales.
