# Informe de implementación y validación

Las fases 1–5 se ejecutaron con la especificación 2.0. El diseño reúne un Cortex-A9 con C standalone, `M_AXI_GP0`, AXI Interconnect 2.1, Processor System Reset 5.0, FIFO MM S 4.2, el IP propio AXIS a SPI, el maestro CLP e ILA 6.2. UART0 se configuró a 115200 baud y 8N1 por polling. El reloj de PL es 100 MHz y el maestro funciona en modo 0, MSB primero, a 500 kHz.

## Ajustes aprobados y código

Se fijaron ModelSim Intel FPGA Starter Edition 2020.1 y VHDL-93, el lote `A5 3C 42 96` y el menú interactivo. El arranque emite el lote una vez. En la opción hex se escribe una palabra de 32 bits y en ASCII se admite hasta 32 caracteres. Se publica TLR igual a cuatro veces el número de bytes SPI. Cada byte ocupa `TDATA[7:0]` de un beat. La opción 1 repite el patrón a solicitud. El `96` aporta un vector que distingue inversión de bits en simulación y en placa.

| Fuente | Procedencia o función |
|---|---|
| `rtl/spi_master.vhd` | Original CLP. SHA-256 `7c243fc5073a66f177120f787a85ee6ae8dec3156bd61de1214b53c5e15ba7cf`. |
| `tb/tb_spi_master.vhd` | Banco original CLP. SHA-256 `4f83f9dbff978370e4aded74506b83f756c03ed24aa3abeb22699029954907ab`. |
| `rtl/axis_adapter.vhd` y `rtl/axis_to_spi.vhd` | Nuevo adaptador de tres estados y wrapper VHDL del IP propio. |
| `tb/tb_axis_adapter.vhd` y `tb/tb_axis_to_spi.vhd` | Bancos autoevaluables de la lógica nueva y el sistema integrado. |
| `software/main.c`, `software/spi_axis.c`, `software/spi_axis.h` | Menú, validación de entrada, driver FIFO y esperas acotadas. |
| `scripts/modelsim/`, `scripts/vivado/`, `scripts/sdk/`, `scripts/hardware/` | Ejecución de pruebas, integración, compilación, demostración y decodificación. |

Los hashes se comprobaron contra el árbol CLP externo y se preservan con `.gitattributes`. El [manifiesto de fuentes y scripts](source_sha256.txt) registra los valores de la entrega.

## Gates y resultados

### S1–S9 · ModelSim

La suite original completa con divisores 2 y 125 registró 69 tramas completadas y seis abortadas por reset previsto en cada caso. La regresión del adaptador pasó. La prueba integrada registró ocho handshakes, siete tramas completas y un aborto intencional. Cada trama completa presentó ocho subidas y ocho bajadas y 1700 ciclos de CS activo. Los negativos de divisor y dato esperado devolvieron código 2. Se conservan WLF, transcripts, stdout, stderr y VCD en `results/phase1/runs/20261205-021312-655/`. [Pruebas y figura de simulación](phase1/rtl_verification.md).

### B1–B3 · Vivado

La ejecución final `20261205-024531-616d05` validó el BD, sintetizó, enrutó y generó bitstream. Los informes registran **WNS 3,373 ns**, **WHS 0,016 ns**, **WPWS 3,750 ns**, cero errores de ruteo y cero errores de DRC. El DRC listó un aviso `RTSTAT-10` del hub de depuración y una observación `REQP-181` de la BRAM de la FIFO. El consumo fue **2234 LUT**, **3186 registros**, **10,5 BRAM tiles** y **0 DSP**. La ILA de 8192 muestras quedó implementada con las diez probes previstas. [Informes Vivado, iteraciones y SHA-256](evidence/phase2/README.md).

### C1 · Xilinx SDK

El build XSCT usó el HDF del proyecto, generó el BSP standalone y enlazó un ELF32 ARM ejecutable. El marcador `MYS_SDK_BUILD_OK` apunta al ELF nuevo. La cabecera indica ARMv7-A, entrada `0x00100000`, y `nm` incluye `main`, `spi_axis_send`, `XLlFfio_LookupConfig` y `XUartPs_Recv`. El BSP generó `XPAR_AXI_FIFO_0_DEVICE_ID` y `XPAR_PS7_UART_0_DEVICE_ID`. El log conserva las líneas de compilación y enlace. [Build XSCT](evidence/phase3/20261205-025152-a06c43/xsct.log), [BSP](evidence/phase3/20261205-025152-a06c43/bsp-api.txt), [ELF](evidence/phase3/20261205-025152-a06c43/elf-header.txt), [SHA-256](evidence/phase3/20261205-025152-a06c43/sha256.txt).

### H1 · Arty Z7-10

Hardware Manager verificó el target Digilent `003017BE94D7A`, la cadena `arm_dap_0` y `xc7z010_1`, y el IDCODE `13722093`. XSCT inicializó el PS, descargó el ELF y arrancó el Cortex-A9 con la ILA armada. El puerto COM3 correspondió al canal UART del mismo adaptador. Los cuatro CSV de la sesión `20261205-030751-968` se decodificaron contra los valores esperados.

| Prueba | Bytes SPI registrados | Evidencia |
|---|---|---|
| Arranque | `A5 3C 42 96` | [Captura decodificada](evidence/phase4/20261205-030751-968/automatico.decode.txt) |
| Hex por UART | `96` | [Captura estricta de una trama](evidence/phase4/20261205-030751-968/hex96.decode.txt) |
| ASCII por UART | `48 45 4C 4C 4F` | [Primeras cuatro tramas](evidence/phase4/20261205-030751-968/hello_1.decode.txt) y [última trama](evidence/phase4/20261205-030751-968/hello_2.decode.txt) |

La ILA presentó ocho subidas y ocho bajadas por trama completa, 100 ciclos entre flancos y 1700 ciclos de CS activo. La frecuencia de 500 kHz se deduce de ese período y de FCLK0 a 100 MHz. `HELLO` requiere 8512 ciclos de CS a CS. El primer segmento registró las cinco aceptaciones AXIS y las primeras cuatro tramas completas. Una repetición del mismo comando permitió capturar completa la trama de `4F`. La instrumentación corresponde a señales internas de la FPGA. [Programación](evidence/phase4/20261205-030751-968/program.log), [UART](evidence/phase4/20261205-030751-968/uart.txt), [comandos](evidence/phase4/20261205-030751-968/commands.txt), [figura de ILA](evidence/phase4/20261205-030751-968/automatico_waveform.png).

## Artefactos y reproducción

- Vivado publicó `build/vivado/latest/system.bit`, `build/vivado/latest/system.hdf`, `build/vivado/latest/system.ltx` y `build/vivado/latest/ps7_init.tcl`.
- SDK publicó `build/sdk/latest/mys_app.elf`. Su manifiesto vincula el ELF con el SHA-256 del HDF.
- El informe académico y la presentación están en `docs/`. El paquete `build/entrega/MyS_TP_fuentes.zip` reúne las fuentes y la documentación para entregar. Los artefactos de programación y la evidencia en bruto permanecen en las carpetas locales.
- [Procedimiento y comandos para repetir](../docs/Guia_Demostracion.md). [Guion de diez minutos](../docs/Guion_Defensa.md).

El host necesitó ejecución nativa fuera del sandbox para ModelSim, Vivado, SDK y los dispositivos USB/JTAG. La demostración mantiene Hardware Server abierto durante la interacción y copia los artefactos verificados a un temporal escribible para que `loadhw` pueda extraer el HDF. Los intentos intermedios quedan preservados en las carpetas de evidencia. No queda un bloqueo técnico abierto. La vinculación formal con el trabajo de carrera o su alternativa y el reconocimiento docente de la reutilización se consignan cuando consten.
