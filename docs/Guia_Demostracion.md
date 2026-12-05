# Reproducir la demostración en Arty Z7-10

Usar PowerShell nativo, Vivado y SDK 2018.3, ModelSim Intel FPGA Starter Edition 2020.1 y Python para decodificar. Ejecutar desde la raíz del proyecto. La placa de la prueba se identificó con serial Digilent `003017BE94D7A`, FPGA `xc7z010` e IDCODE `13722093`. Windows presentó la otra interfaz del mismo dispositivo como `COM3`. El lanzador valida la identidad, la asociación de COM y los SHA-256 de la entrega Vivado/SDK antes de programar por JTAG volátil.

```powershell
& './scripts/modelsim/Test-ModelSim.ps1' -ModelSimBin 'C:\intelFPGA\20.1\modelsim_ase\win32aloem'
& './scripts/vivado/Get-DigilentBoard.ps1'
& './scripts/vivado/Build-Vivado.ps1' -IlaDepth 8192 -WorkDirectory (Join-Path $env:TEMP 'mys-v')
& './scripts/sdk/Build-Sdk.ps1'
& './scripts/hardware/Invoke-Demo.ps1' -ComPort COM3
```

Los ejecutables antiguos se comprobaron fuera del sandbox. El preset se descarga del commit fijado y se comprueba con su manifiesto. Cada etapa escribe evidencia nueva. Resolver cada gate antes de ejecutar la siguiente etapa. Cerrar programas que tengan abierto el COM de la placa antes de la demostración automatizada.

## Secuencia de JTAG, ILA y UART

1. Identificar la placa en Hardware Manager. Usar el bit y LTX de `build/vivado/latest/` para la programación volátil y verificar el estado de startup.
2. Mantener Hardware Server en el puerto 3121. Seleccionar Cortex-A9 #0 con XSCT y ejecutar `rst -processor`. Cargar el mapa del HDF en una carpeta local escribible, inicializar PS y aplicar `ps7_post_config`. Descargar `build/sdk/latest/mys_app.elf` y mantener el procesador detenido.
3. Abrir COM3 a 115200 baud, 8N1 y sin control de flujo. Refrescar el dispositivo con el LTX y seleccionar la ILA. Configurar 8192 muestras, posición 256 y condición `TDATA=000000A5`, `TVALID=1`, `TREADY=1`. Armar con `run_hw_ila` y ejecutar `con` en XSCT. La aplicación envía el patrón de arranque una vez y abre el menú.
4. Para `96`, armar con flanco descendente de CS_n. En el menú elegir `2` y enviar dos dígitos `96`. Para `HELLO`, elegir `3`, armar primero por handshake de `48` y enviar la cadena. Repetir `HELLO` armando por `4F` para obtener la última trama completa. Las dos capturas cubren el lote de cinco bytes. La opción `1` repite el lote automático a demanda.
5. Usar `wait_on_hw_ila`, `upload_hw_ila_data` y `write_hw_ila_data -csv_file`. El script deja el `.ila`, CSV, log de comandos y transcripción UART en la ruta `EVIDENCE_DIR` que imprime. Decodificar cada archivo.

```powershell
# Sustituir esta ruta por EVIDENCE_DIR de una nueva ejecución.
$run = 'results/evidence/phase4/20261205-030751-968'
python -X utf8 scripts/hardware/decode_ila.py "$run/automatico.csv" --strict --expect A5 3C 42 96
python -X utf8 scripts/hardware/decode_ila.py "$run/hex96.csv" --strict --expect 96
python -X utf8 scripts/hardware/decode_ila.py "$run/hello_1.csv" --expect 48 45 4C 4C
python -X utf8 scripts/hardware/decode_ila.py "$run/hello_2.csv" --expect 4F
```

La consola confirma finalización en AXIS. El CSV de la ILA permite comprobar el contenido SPI, ocho subidas y ocho bajadas de SCLK, 100 ciclos por semiperíodo y 1700 ciclos de CS activo. Los archivos de programación y las capturas en bruto permanecen en las áreas locales de build y resultados.
