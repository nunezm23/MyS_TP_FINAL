# Flujo reproducible con Vivado/SDK 2018.3 y ModelSim local

> Comprobaciones y procedimientos de fase 0. Para el alcance aprobado, los gates y las capturas de la demostración, aplicar la [especificación vigente](../PROJECT_SPECIFICATION.md) y el [plan](implementation_plan.md).

Usar PowerShell nativo. Resolver rutas desde la raíz del checkout y usar `&` con una ruta por argumento. En Tcl, usar `[file join ...]`, `[file normalize ...]` y una lista de argumentos. Ejecutar cada fase en su propia ruta de `build/`, con logs, versiones y códigos de salida. Para herramientas antiguas, usar una ruta local corta con permisos de escritura si el TEMP administrado o OneDrive introduce problemas. Registrar tanto el exit code del nativo como el marcador de prueba y los artefactos esperados. Una excepción de PowerShell al arrancar un ejecutable puede dejar `$LASTEXITCODE` con el valor del proceso anterior.

## ModelSim

Ejecutado con Intel FPGA Starter Edition 2020.1 fuera del sandbox, desde un TEMP real y corto. El [registro de comandos](evidence/modelsim/clp_regression_status.txt) detalla vmap -c, vlib work, vmap work work, vcom -93 -work work y vsim -c con la suite original y el negativo. El [DO aislado](evidence/modelsim/clp_regression.do) tiene un límite de 2 ms simulados para el divisor 125. La suite reportó UNIT_PASS y BATCH_COMPLETE en stdout, el negativo RX_EXPECTED_MISMATCH salió con código 2. La primera comprobación del wrapper buscó BATCH_COMPLETE en el transcript de vsim y devolvió 6. Se corrigió la validación comprobando el marcador en stdout capturado y confirmando ambas salidas nativas. En futuras fases archivar tanto el transcript como stdout y fijar también un timeout de proceso. En la [auditoría CLP](clp_reuse_analysis.md) se detalla la fuente intacta y su cobertura. Para la fase 1, crear un directorio de simulación y un `.ini` local, crear y mapear `work`, compilar maestro, adaptador, wrapper y bancos en ese orden con `vcom -93`, salvo el banco original si requiere otra opción. Ejecutar cada suite en `vsim -c` con su propio `-l` y `-wlf`, y un DO que fije política de assertions, registre señales relevantes, ejecute con watchdog y propague el fallo. Confirmar en el log el marcador final de cada banco y comprobar que un caso negativo devuelve un código no cero. Para evidencia visual, abrir el WLF en ModelSim, cargar agrupaciones de señales e incluir cursores y escalas de handshake y SPI. Conservar WLF y transcript asociados a cada imagen.

## Vivado e IP Packager

Ejecutado en fase 0: `vivado.bat -mode batch -source <probe.tcl> -log <probe.log> -journal <probe.jou>`, con catálogo y componentes en un BD aislado en memoria. La evidencia específica está en [environment.md](environment.md).

Secuencia propuesta para fase 2. Mantener scripts separados con un lanzador Tcl que detenga la ejecución y devuelva fallo ante errores:

1. Crear proyecto de empaquetado con `create_project ... -part xc7z010clg400-1`, `add_files`, `set_property top axis_to_spi [current_fileset]` y `update_compile_order -fileset sources_1`. Ejecutar `ipx::package_project -root_dir $ipdir -vendor mys.local -library user -taxonomy /UserIP -import_files`. Fijar VLNV, top y grupos synthesis/simulation. Verificar los mapas de `S_AXIS` y asociar con `ipx::associate_bus_interfaces -busif S_AXIS -clock s_axis_aclk -reset s_axis_aresetn $core`. Revisar reset activo bajo, guardar el core y validar `ipx::check_integrity`. El proyecto del SoC registra la ruta empaquetada con `set_property ip_repo_paths ... [current_project]` y `update_ip_catalog`.
2. Crear proyecto del SoC con la misma parte. Preparar el preset de Arty Z7-10 en una ruta de build y configurarlo con `set_param board.repoPaths`; resolver `digilentinc.com:arty-z7-10:part0:1.1` por consulta y confirmar que coincide con la parte. Ejecutar `create_bd_design`, crear PS7 5.5 y aplicar el preset DDR/MIO con `apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} [get_bd_cells ps]`. Habilitar GP0 y FCLK0 a 100 MHz. PS UART se usa como consola si se configura en el BSP. Verificar DDR y FIXED_IO expuestos.
3. Instanciar Interconnect 2.1 con 1 SI y 1 MI, Processor System Reset 5.0, FIFO 4.2, IP propio e ILA 6.2. Conectar GP0→Interconnect→`S_AXI` FIFO, FIFO `AXI_STR_TXD`→`S_AXIS`, puertos ACLKn, reset apropiado y probes. Consultar las propiedades/pines en los logs antes de usar `set_property -dict`; no emplear automatización del BD para resolver conexiones dudosas sin revisar su resultado.
4. Ejecutar `assign_bd_address`, `validate_bd_design`, `save_bd_design`. Verificar mapa, frecuencia y metadatos de reset. Ejecutar `generate_target all [get_files system.bd]`, `make_wrapper -files [get_files system.bd] -top`, agregar el wrapper y fijarlo como top.
5. Ejecutar `launch_runs synth_1`/`wait_on_run synth_1`, luego `launch_runs impl_1 -to_step write_bitstream`/`wait_on_run impl_1`. Verificar los estados de runs y existencia de bitstream. Con `open_run impl_1`, emitir `report_utilization`, `report_timing_summary`, `report_drc` y `write_debug_probes -force <design.ltx>`. Revisar WNS, WHS, restricciones y DRC.
6. Exportar HDF de SDK 2018.3 con el flujo de sintaxis local `write_hwdef -force $hwdef` y `write_sysdef -force -hwdef $hwdef -bitfile $bit $hdf` (agregar `-meminfo $mmi` si hay un MMI real). Obtener `ps7_init.tcl` y mapa del mismo handoff. Revisar que SDK reconoce `system.hdf`. Interfaz gráfica de respaldo: validar BD, generar wrapper, generar bitstream y usar **File > Export > Export Hardware** con bitstream incluido. Usar Tcl Console para guardar el comando reproducible y comparar generados.

Referencia de empaquetado. [UG1118 2018.3](https://docs.amd.com/v/u/2018.3-English/ug1118-vivado-creating-packaging-custom-ip).

## SDK, compilador y UART

Ejecutado: `xsct.bat probe.tcl` con `puts [version]` y `puts [help <cmd>]`; `arm-none-eabi-gcc.exe --version` y compilación de un objeto freestanding `-mcpu=cortex-a9`, inspeccionado con `arm-none-eabi-readelf.exe -h`. La compilación ARM salió del sandbox con autorización tras un fallo del cargador. El objeto ELF32 ARM EABI5 acredita el compilador. El flujo XSCT generó BSP y enlazó el ELF de un HDF Zed incluido por el fabricante desde un TEMP corto fuera del sandbox. Ver el [script de comprobación](evidence/sdk/sdk_smoke.tcl) y [el log](evidence/sdk/sdk_hdf_build.log). Validar un ELF del build actual y exigir un marcador final de éxito; en la sonda HSI fallida el launcher devolvió 0 incluso cuando Tcl llamó a exit 2.

Propuesto para fase 3 con el HDF propio. Sintaxis principal verificada en ayuda local:

```tcl
setws $workspace
createhw -name mys_hw -hwspec $hdf
createbsp -name mys_bsp -hwproject mys_hw -proc ps7_cortexa9_0 -os standalone
createapp -name mys_app -hwproject mys_hw -proc ps7_cortexa9_0 -bsp mys_bsp -os standalone -lang C -app {Empty Application}
importsources -name mys_app -path $source_dir
projects -build
```

Si el linker del template requiere ajuste, generar desde los rangos DDR del HDF en SDK y reproducir la importación con `importsources ... -linker-script`; verificar secciones, entry y símbolos con `readelf -h -S`, `nm` y el mapa de enlace. Si se habilita consola, comprobar `configbsp -bsp mys_bsp -os` y seleccionar `stdin`/`stdout` con el nombre registrado por el BSP (si corresponde, `ps7_uart_0`), ejecutar `regenbsp -bsp mys_bsp` y recompilar. Consultar `system.mss` y `xparameters.h`. Depuración futura con `bpadd -addr &main`, `stop`, `con`, comandos de lectura, sin conflictos con el cliente de Hardware Manager. [UG1208 2018.3](https://docs.amd.com/api/khub/documents/6fJtIUigkHjy5p9acOJBTQ/content).

## JTAG e ILA

Ejecutado: en Vivado `open_hw`, `connect_hw_server -url localhost:3121`, `get_hw_targets -quiet`, `disconnect_hw_server`, `close_hw`. Servidor 2018.3 respondió. La lista de targets quedó vacía. `open_hw_manager` devolvió comando no reconocido en 2018.3. `load_features labtools` más `puts [help <cmd> -syntax]` verificó los comandos de ILA y sus flags sin dispositivo.

Propuesto para fase 4 tras autorización. Verificar `get_hw_targets`; seleccionar objetivo por nombre/ID, abrirlo y verificar `get_hw_devices` antes de asignar objetos. Programar por JTAG en sesión de Hardware Manager con `PROGRAM.FILE`, `PROBES.FILE` y `program_hw_devices $device`. Con XSCT conectar al mismo servidor, verificar `targets`, cargar el mapa con `loadhw`, detener el Cortex-A9 y aplicar `ps7_init`/`ps7_post_config` desde el Tcl generado por ese HDF. Descargar con `dow $elf` sin continuar. Si se usa reinicio de núcleo, hacerlo antes de armar. Volver a Hardware Manager con FCLK operativo, aplicar `refresh_hw_device $device`, seleccionar la ILA con `get_hw_ilas` y sus probes con `get_hw_probes`.

Configurar posición de disparo y condición con `CONTROL.TRIGGER_POSITION` del objeto ILA y `TRIGGER_COMPARE_VALUE` del probe, verificando los nombres y valor de flanco en el objeto de 2018.3. Para un flanco descendente elegir `F` en la GUI o comprobar `eq1'bF` con el probe seleccionado. `run_hw_ila $ila` arma. Ejecutar `con` desde XSCT y capturar desde Vivado:

```tcl
wait_on_hw_ila -timeout 1 $ila
set data [upload_hw_ila_data $ila]
write_hw_ila_data -force captura.ila $data
write_hw_ila_data -force -csv_file captura.csv $data
```

El timeout se expresa en minutos. Abrir Hardware Manager → Waveform para seleccionar escalas, cursores y exportar la vista. Guardar hashes de bit, LTX, HDF y ELF, logs y captura. Para validar orden en CSV, localizar flancos ascendentes de SCLK con CS bajo, acumular MOSI MSB primero y comparar contra la secuencia de handshakes. La GUI también permite ajustar y conservar el trigger para repetir. [UG908 2018.3](https://docs.amd.com/v/u/2018.3-English/ug908-vivado-programming-debugging).
