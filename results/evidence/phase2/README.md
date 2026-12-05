# Fase 2 · Build Vivado 2018.3

**Gate B1–B3: PASS.** La ejecución `20261205-024531-616d05` empaquetó el IP `mys.local:user:axis_to_spi:1.0`, validó el BD, sintetizó e implementó para `xc7z010clg400-1` y exportó bitstream, LTX y HDF con PS7 init. La ILA conserva las diez probes y 8192 muestras a 100 MHz. Vivado asignó el segmento de la FIFO a `0x43C00000/64 KiB`. El software obtiene el identificador desde el BSP.

| Métrica enrutada | Resultado |
|---|---:|
| LUT | 2234 / 17600 (12,69 %) |
| Registros | 3186 / 35200 (9,05 %) |
| BRAM tiles | 10,5 / 60 (17,50 %) |
| DSP | 0 / 80 (0,00 %) |
| WNS / WHS / WPWS | 3,373 / 0,016 / 3,750 ns |
| Endpoints fallidos setup/hold/pulse | 0 / 0 / 0 |
| Endpoints internos sin restricción máxima | 0 |
| Nets con errores de ruta | 0 |

El DRC final reportó cero errores y cero avisos críticos. Registró `RTSTAT-10` para redes internas de depuración sin cargas enrutables y `REQP-181` como observación de modo BRAM de la FIFO. El HDL generado confirmó los dos extremos y la sonda en cada señal AXIS. El aviso `BD 41-1271` se refiere al reemplazo explícito de la conexión escalar automática por estas redes verificadas.

Durante la iteración, el sandbox impidió que el empaquetador validara el top VHDL, por lo que se ejecutó desde un temporal nativo corto. Se corrigieron los argumentos de `connect_bd_intf_net` y el fanout de las sondas sobre los dos extremos AXIS. Las primeras ejecuciones y el intento detenido por conexiones atadas a cero quedan archivados por separado.

Comandos desde la raíz, con los permisos de herramienta aplicables:

```powershell
& './scripts/vivado/Get-DigilentBoard.ps1'
& './scripts/vivado/Build-Vivado.ps1' -IlaDepth 8192 -WorkDirectory (Join-Path $env:TEMP 'mys-v')
```

El preset usa XML de un commit fijado, validado por SHA-256 al aprovisionar. Las exportaciones de uso local están en `build/vivado/latest/`. El bitstream incluido en el HDF coincide por SHA-256 con el archivo `.bit` publicado.

- [Comandos y argumentos](20261205-024531-616d05/command.txt)
- [Timing](20261205-024531-616d05/timing_summary.rpt), [restricciones](20261205-024531-616d05/check_timing.rpt), [ruteo](20261205-024531-616d05/route_status.rpt)
- [Utilización enrutada](20261205-024531-616d05/utilization_routed.rpt), [utilización jerárquica](20261205-024531-616d05/utilization_hierarchical.rpt), [DRC](20261205-024531-616d05/drc.rpt)
- [Conexiones AXIS/ILA](20261205-024531-616d05/axis-connection-excerpt.txt), [SHA-256](20261205-024531-616d05/sha256.txt)
