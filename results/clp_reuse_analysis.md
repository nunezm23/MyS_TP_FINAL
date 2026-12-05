# Auditoría de reutilización del proyecto CLP

> Registro de fase 0. La [especificación aprobada](../PROJECT_SPECIFICATION.md) mantiene intactos el maestro y su banco y fija el patrón nuevo para este proyecto.

## Procedencia y estructura

Se inspeccionó `C:\Users\mnnun\OneDrive\Desktop\CLP_TP_FINAL` como referencia de solo lectura. Los Tcl `scripts/spi/build-spi.tcl` y el XDC `constraints/spi_demo.xdc` identifican Arty Z7-10, Zynq-7010 `xc7z010clg400-1`, CLK125 y período de 8 ns. El informe `docs/validation/phase0-hardware-validation.md` registra históricamente un contador comprobado sobre la placa y una medición de 20 ciclos en 21,81 s. Es evidencia del proyecto anterior. `build/spi-vivado/` contiene builds base e ILA con `utilization_synth.rpt`, `utilization_routed.rpt`, `utilization_hierarchical.rpt`, `timing_summary.rpt` y `metrics.json`, por ejemplo `ila-20261010-205029-104/`. Esos números pertenecen a CLP.

| Área | Elementos relevantes | Decisión |
|---|---|---|
| `rtl/` | `spi_master.vhd`, `spi_slave_demo.vhd`, `spi_demo_scheduler.vhd`, `spi_demo_checker.vhd`, `spi_demo_core.vhd`, `spi_demo_top.vhd`, `spi_demo_pkg.vhd` | Copiar únicamente maestro tras aprobación. El core reúne la demostración CLP. El top y su XDC conectan el contexto de placa CLP. Scheduler, checker, slave y paquete sirven a la demostración anterior. |
| `tb/` | `tb_spi_master.vhd`, `tb_spi_slave_demo.vhd`, `tb_spi_demo_control.vhd`, `tb_spi_demo_pair.vhd`, `tb_spi_demo_top.vhd`, `tb_spi_integration.vhd`, `tb_spi_negative.vhd`, monitor y slave behavioral | Copiar solo el banco unitario del maestro. Sus estímulos MISO son internos y su scoreboard está incorporado. Los TB de adaptador e integración MyS serán propios. |
| `scripts/spi/` | `run-unit.do`, `run-system.do`, `Test-SpiMaster.ps1`, `Test-SpiSystem.ps1`, `build-spi.tcl`, `insert-ila.tcl`, `plot-waveform.py` | Adaptar prácticas de assertions y logging de batch. Los Tcl de implementación son referencias para Vivado/ILA. |
| `scripts/phase0/`, `scripts/hardware-validation/` | Smoke de herramientas, ejecución capturada, descubrimiento JTAG, preflight y análisis de captura | Aprovechar ideas de dataset, hashes, fallo explícito y timeouts. Los scripts CLP de hardware tienen supuestos de dispositivos y probes propios de ese diseño. |
| `constraints/`, `experiments/`, `.phase0/`, `docs/`, `openspec/`, `build/`, `Entrega_CLP/` | XDC, contador, comprobaciones históricas, documentación y resultados del build, entregables | Conservar como referencias. El README corresponde a una etapa histórica anterior a los archivos RTL finales que se identifican en el árbol. |

## Fuentes candidatas y SHA-256

| Ruta absoluta | SHA-256 |
|---|---|
| `C:\Users\mnnun\OneDrive\Desktop\CLP_TP_FINAL\rtl\spi_master.vhd` | `7c243fc5073a66f177120f787a85ee6ae8dec3156bd61de1214b53c5e15ba7cf` |
| `C:\Users\mnnun\OneDrive\Desktop\CLP_TP_FINAL\tb\tb_spi_master.vhd` | `4f83f9dbff978370e4aded74506b83f756c03ed24aa3abeb22699029954907ab` |

`Get-FileHash -Algorithm SHA256` confirmó igualdad con los dos equivalentes de `Entrega_CLP\SPI_FPGA_Codigo_Fuente\rtl\spi_master.vhd` y `Entrega_CLP\SPI_FPGA_Codigo_Fuente\tb\tb_spi_master.vhd`, y con los valores publicados en `PROJECT_SPECIFICATION.md`. Tras aprobación, copiar las fuentes de `rtl/` y `tb/` y repetir el hash. El maestro y el banco pueden mantenerse byte a byte, incluidas sus aserciones. No dependen de `spi_demo_pkg`, del slave de CLP ni de primitivas del fabricante. Ambos compilaron juntos con los paquetes IEEE y VHDL-93.

## Contrato exacto del maestro

```vhdl
entity spi_master is
  generic (HALF_PERIOD_CYCLES : integer := 125);
  port (
    clk, rst, start : in std_logic;
    tx_data : in std_logic_vector(7 downto 0);
    spi_miso : in std_logic;
    spi_sclk, spi_mosi, spi_cs_n : out std_logic;
    rx_data : out std_logic_vector(7 downto 0);
    busy, done : out std_logic
  );
end entity;
```

El generic `D=HALF_PERIOD_CYCLES` acepta 2…65535 y dimensiona el contador a `ceil(log2(D))`. El TB original usa reloj de 8 ns y divisor por omisión 125. MyS instancia D=100 con FCLK0 a 100 MHz para conservar `100 MHz/(2*100)=500 kHz`. El RTL corre todo sobre `clk` y genera SCLK como dato registrado. `rst` es síncrono activo alto. En cada flanco ascendente con reset activo limpia estado, TX/RX, contador, historial y salidas, deja CS_n alto, SCLK/MOSI bajos y BUSY/DONE bajos. Un START alto tras reset se acepta si el historial se limpió y coincide con IDLE. MyS mantiene START bajo durante reset.

| Evento | Comportamiento |
|---|---|
| `n0`, START 0→1 en IDLE | Captura TX, baja CS_n, presenta bit 7, sube BUSY y pasa a TRANSFER. El historial de START también se actualiza ocupado, por lo que los flancos ocupados se descartan y mantener alto el nivel no repite. |
| `n0+D` … `n0+15D` | Ocho subidas de SCLK con separación 2D. MISO se lee en el flanco de `clk` que programa cada subida, en el índice correspondiente. |
| `n0+2D` … `n0+16D` | Ocho bajadas. Las siete primeras actualizan MOSI al bit siguiente. La última conserva bit 0 y entra a CS_HOLD. |
| `n0+17D` | Tras D ciclos adicionales, sube CS_n, limpia MOSI, publica RX, baja BUSY, emite DONE por un ciclo y vuelve a IDLE. |

Modo 0, CPOL=0, CPHA=0, MSB primero, exactamente ocho bits por CS. CS setup y hold de un semiperíodo cada uno. A 100 MHz: D=100 equivale a 1 µs y CS activo a 17 µs. Para base MyS, amarrar `spi_miso => '0'` y dejar `rx_data => open`.

## Qué comprueba el banco original

`tb_spi_master.vhd` ofrece D=125, `FULL_SUITE` y `WRONG_EXPECTED`. Integra estímulos de MISO y un monitor que cuenta aceptaciones, tramas completas y abortos. Compara TX/RX, orden de bits, conteo de flancos, setup/hold, actualización de MOSI, pulso DONE y BUSY, reposo, espacios entre transferencias y casos de START mantenido u ocupado. La suite completa añade patrones walking-bit, transferencia mínima n17D+1, retardos MISO próximos a los límites, variación de MISO en reposo y resets en seis instantes de la trama. Cuenta abortos de forma explícita y tiene watchdog general y por trama. La suite no cubre backpressure AXIS. El wrapper, la FIFO y la placa MyS tienen gates propios.

## Regresión aislada ejecutada

ModelSim Intel FPGA Starter Edition 2020.1, build 2020.02, ejecutado fuera del sandbox con autorización de prueba. En TEMP aislado `vmap -c`, `vlib work`, `vmap work work`, `vcom -93 -work work <maestro> <banco>` y `vsim -c` lanzaron directamente los originales. `FULL_SUITE=true` con D=125 devolvió 0 y registró `UNIT_PASS D=125`, 75 aceptadas, 69 completadas, 6 abortadas, 20 escenarios y `BATCH_COMPLETE` en stdout. `WRONG_EXPECTED=true` devolvió 2 por `RX_EXPECTED_MISMATCH`. Los WLF se generaron en el temporal, quedaron fuera de Git y tienen hashes registrados. El DO aplica 2 ms de límite simulado, registra señales y falla si el banco no llegó a `finished`. La primera guardia de wrapper leyó solo el transcript y devolvió 6 porque el marcador Tcl aparece en stdout. Las salidas nativas se verificaron independientemente en el stdout capturado.

Ver [comandos, salida por paso y hashes WLF](evidence/modelsim/clp_regression_status.txt), [suite](evidence/modelsim/clp_suite.log), [negativo](evidence/modelsim/clp_negative.log) y [DO de prueba](evidence/modelsim/clp_regression.do). El flujo futuro archiva stdout y transcript, revisa ambos marcadores, incluye timeout externo y abre el WLF con `vsim -view <archivo.wlf>` en GUI. Para capturas académicas, seleccionar los casos y cursores desde el WLF real y etiquetar la simulación por separado de ILA.
