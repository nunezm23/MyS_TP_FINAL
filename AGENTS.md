# Reglas del agente — TP MyS
- Leer PROJECT_SPECIFICATION.md íntegro y las fuentes en references/ antes de editar. Es la fuente de verdad; el PDF docente prevalece si hay conflicto.
- El proyecto es académico y mínimo. No agregar DMA, IRQ, UART interactiva, SPI Slave, retorno, Linux, frameworks ni hardening de producción.
- Usar Vivado/SDK 2018.3 y ModelSim 2020.3 locales. No instalar, actualizar ni cambiar configuración global sin autorización. No asumir nombres de IP, propiedades Tcl o API del BSP: verificarlos.
- Mantener originales de references/ y maestro SPI/TB intactos. Trabajar en carpeta nueva; excluir generados de git. Documentar procedencia y hashes.
- Primera etapa: exploración de solo lectura, reportar entorno y bloqueos antes de implementar. Después de aprobación, ejecutar fases y corregir errores dentro del alcance; no pedir aprobación por cada ajuste menor. Consultar antes de cambios de arquitectura o uso de hardware físico. No programar flash.
- No falsificar PASS, capturas, utilización ni timing. Guardar comandos, logs, resultados y versiones. No avanzar con gate fallido. Si no se puede ejecutar una herramienta, declarar NOT RUN y motivo.
- Escribir código simple, comentarios en español, nombres claros. Priorizar reproducibilidad y comprensión del alumno. Documentar las interfaces y explicar cómo defender el trabajo.
- Entregar informe y presentación solo con evidencias reales; distinguir simulación de ILA. No atribuir IP Xilinx al alumno.
