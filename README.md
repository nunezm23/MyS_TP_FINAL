# TP final de Microarquitecturas y Softcores

Una aplicación C standalone en el Cortex-A9 de la Arty Z7-10 escribe datos por GP0 a una FIFO MM→AXIS. Un IP propio recibe cada palabra de 32 bits y transmite su byte bajo por SPI modo 0, MSB primero y 500 kHz. Vivado ILA observa los handshakes AXIS y las señales SPI internas.

## Alcance y herramientas

- Parte `xc7z010clg400-1`, Vivado y Xilinx SDK 2018.3, ModelSim Intel FPGA Starter Edition 2020.1, VHDL-93 y PowerShell nativo de Windows.
- UART0 del PS a 115200 baud, 8N1. Al arrancar envía `A5 3C 42 96` una vez. El menú permite repetir el lote, enviar un byte con dos dígitos hexadecimales o enviar hasta 32 caracteres ASCII.
- La demostración valida el arranque, el comando hex `96` y el comando ASCII `HELLO` con ILA y UART. Cargar por JTAG volátil en la placa identificada y conservar QSPI y SD intactas.

## Implementación y reproducción

1. Leer la [especificación vigente](PROJECT_SPECIFICATION.md) y las [reglas del repositorio](AGENTS.md).
2. Consultar el [plan y los criterios de aceptación](results/implementation_plan.md). Las fases están autorizadas y se ejecutan secuencialmente.
3. Consultar [entorno](results/environment.md), [reutilización CLP](results/clp_reuse_analysis.md), [trazabilidad docente](results/academic_traceability.md), [flujo de herramientas](results/toolchain_workflow.md) y [preparación de fase 0](results/implementation_readiness.md) para evidencia y comandos de partida.
4. Conservar bitstream, HDF, LTX y ELF en el área local de build. Guardar logs y evidencia seleccionada en el área persistente `results/`, con referencias a la ejecución que los produjo. El paquete académico contiene las fuentes, TB, scripts, informe PDF y presentación. Los generados de herramientas quedan en el área local de demostración.

La implementación y la validación en placa quedaron cerradas. Para repetir los comandos, consultar la [guía de demostración](docs/Guia_Demostracion.md). Para la defensa, usar el [informe académico](docs/Informe_TP_Final.pdf), la [presentación](docs/Presentacion.pdf) y el [guion de diez minutos](docs/Guion_Defensa.md). El [informe de implementación](results/implementation_report.md) vincula los gates y la evidencia.

La consigna docente está en la raíz y los 21 PDF de clase en `ClasesMicroArquitectura/`. El maestro SPI y su banco se obtienen del CLP original, con los hashes registrados en la especificación.
