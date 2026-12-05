# Reglas del agente — TP MyS
- Leer PROJECT_SPECIFICATION.md íntegro y los originales en la raíz y ClasesMicroArquitectura/ antes de editar. El PDF docente prevalece si hay conflicto.
- El proyecto académico incluye UART0 interactiva del PS por polling. No agregar DMA, IRQ, UART personalizada, SPI Slave, retorno, Linux, RTOS, frameworks ni hardening de producción.
- Usar Vivado/SDK 2018.3, ModelSim Intel FPGA Starter Edition 2020.1, VHDL-93 y PowerShell nativo. No instalar, actualizar ni cambiar configuración global sin autorización. Verificar nombres de IP, propiedades Tcl y API del BSP.
- Conservar originales de clase y del proyecto CLP. Copiar el maestro SPI y su TB sin modificaciones y verificar hashes. Usar carpetas separadas para generados, excluirlos de Git y de la entrega de fuentes, y conservar evidencia persistente del proyecto.
- La exploración quedó aprobada. Ejecutar secuencialmente las fases 1–5 con sus gates. La autorización incluye detectar, programar y resetear por JTAG volátil la Arty Z7-10 verificada, inicializar PS, ejecutar ELF, usar UART y capturar ILA. Consultar antes de cambios de arquitectura. No escribir flash QSPI ni tarjeta SD.
- No falsificar PASS, capturas, utilización ni timing. Guardar comandos, logs, resultados y versiones. No avanzar con gate fallido. Si no se puede ejecutar una herramienta, declarar NOT RUN y motivo.
- Escribir código simple, comentarios en español, nombres claros. Priorizar reproducibilidad y comprensión del alumno. Documentar las interfaces y explicar cómo defender el trabajo.
- Entregar informe y presentación solo con evidencias reales; distinguir simulación de ILA. No atribuir IP Xilinx al alumno.
