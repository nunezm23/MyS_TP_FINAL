# Fase 1 · Verificación RTL

**Gate S1–S9: PASS.** ModelSim Intel FPGA Starter Edition 2020.1 ejecutó la regresión desde PowerShell nativo con VHDL-93. Los archivos del maestro y del banco CLP se copiaron byte a byte y se verificaron al comienzo de la ejecución.

| Caso | Resultados observados |
|---|---|
| Banco CLP | D=2 y D=125 en suite completa, 75 aceptadas, 69 completadas y 6 abortadas por reset en cada suite. D=3, 7 y 65535 completaron 2 tramas por caso. Todas las ejecuciones positivas devolvieron 0. |
| Negativos del CLP | D=0, 1 y 65536 provocaron `SPI_INVALID_DIVIDER`. El error de dato esperado provocó `RX_EXPECTED_MISMATCH`. Cada caso devolvió 2. |
| Adaptador | 3 handshakes y 3 pulsos START. Validó captura y estabilidad del byte, espera de DONE, backpressure con el beat siguiente y recuperación tras reset. |
| Integrado | 8 handshakes, 8 START, 7 tramas completas y 1 aborto por reset. Decodificó `A5 3C 42 96 00 FF 96`. Cada trama completa tuvo 8 subidas y 8 bajadas, pasos de 100 ciclos y CS activo 1700 ciclos. |

El archivo [waveform_96_modelsim.png](waveform_96_modelsim.png) se trazó con datos del VCD integrado. El muestreo de MOSI en las ocho subidas de SCLK decodificó `10010110`; el flanco de apertura de CS se produjo a 51.145 µs en la simulación. Esta evidencia es de ModelSim.

Repetir desde la raíz con `& './scripts/modelsim/Test-ModelSim.ps1' -ModelSimBin 'C:\intelFPGA\20.1\modelsim_ase\win32aloem'` fuera del sandbox si Windows bloquea los ejecutables. La ejecución `20261205-021312-655` queda en `results/phase1/runs/`, con `commands.txt`, `source-hashes.txt`, logs, transcripts, WLF y VCD. El directorio de ejecuciones queda fuera del paquete de fuentes y de Git.
