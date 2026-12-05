# Guion de defensa de diez minutos

Abrir [la presentación](Presentacion.pdf) y tener a mano [la guía de demostración](Guia_Demostracion.md). Usar las capturas guardadas para explicar el efecto de cada comando, incluso durante una demostración en vivo.

| Diapositiva | Tiempo acumulado | Guion |
|---|---|---|
| 1. Conversor | 0:00–0:30 | El Cortex-A9 envía bytes desde C. La lógica programable convierte cada transferencia AXIS en una trama SPI observable desde JTAG. |
| 2. Arquitectura | 0:30–1:50 | Seguir el recorrido de un byte. GP0 escribe registros AXI4-Lite y la FIFO presenta `TVALID`, `TDATA` y `TLAST`. La ILA recibe copias de señales internas. Identificar los bloques Xilinx, el maestro propio de CLP y el adaptador nuevo. |
| 3. FSM | 1:50–3:20 | Dibujar el flanco donde coinciden `TVALID` y `TREADY`. Explicar el registro del byte y el ciclo `START_SPI`. En `WAIT_SPI` la palabra siguiente espera en la FIFO. `DONE` devuelve la FSM a `IDLE`. Un reset durante una trama la aborta. |
| 4. Software | 3:20–4:30 | Para un byte se escribe una palabra completa y TLR vale 4. Para el lote de arranque vale 16. Mostrar la opción 2 y la opción 3. El estado de finalización del FIFO representa la entrega a AXIS. |
| 5. Simulación | 4:30–5:40 | Recorrer las ocho subidas de SCLK sobre el VCD de `96`. La inversión produciría `69`. Explicar cómo el banco reconstruye MOSI y cuenta las aceptaciones y los abortos. La prueba negativa del maestro devolvió 2. |
| 6. Implementación | 5:40–6:50 | Indicar el margen de setup y hold. La ILA aporta parte del consumo de BRAM. Identificar para qué se usan bitstream, LTX, HDF y ELF. |
| 7. Prueba física | 6:50–9:10 | Mostrar la captura de arranque y localizar los cuatro pulsos de aceptación AXIS. Mostrar en la consola el envío de `96` y `HELLO`. Explicar que cinco tramas necesitan 8512 ciclos y que las dos capturas de `HELLO` permiten reconstruir `48 45 4C 4C 4F`. |
| 8. Cierre | 9:10–10:00 | Decir qué evidencias permiten defender el handshake, el orden MSB y la temporización. Identificar el alcance de la validación digital interna. |
