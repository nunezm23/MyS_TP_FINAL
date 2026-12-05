"""Comprueba las tramas SPI completas de una captura CSV de Vivado ILA."""

import argparse
import csv
import re
import sys
from typing import NamedTuple


SEMIPERIODO = 100
RELOJ_PL_HZ = 100_000_000
RADICES = {
    "BIN": 2, "BINARY": 2, "HEX": 16, "HEXADECIMAL": 16,
    "UNSIGNED": 10, "DECIMAL": 10,
}


class Muestra(NamedTuple):
    indice: int
    cs_n: int
    sclk: int
    mosi: int
    tdata: int
    tready: int
    tvalid: int


def columna(cabecera, nombre):
    coincidencias = [
        campo for campo in cabecera
        if re.sub(r"\[[\d:]+\]$", "", campo.rsplit("/", 1)[-1].strip()) == nombre
    ]
    if len(coincidencias) != 1:
        raise ValueError(f"Se esperaba una sola columna para {nombre}")
    return coincidencias[0]


def valor(texto, base):
    texto = texto.strip().replace("_", "")
    if texto.lower().startswith("0x"):
        return int(texto, 16)
    if base == 2 and texto.lower().startswith("0b"):
        return int(texto, 2)
    return int(texto, base)


def leer_muestras(archivo):
    with open(archivo, newline="", encoding="utf-8-sig") as entrada:
        lector = csv.DictReader(entrada)
        if not lector.fieldnames:
            raise ValueError("CSV sin cabecera")
        nombres = (
            "Sample in Buffer", "spi_cs_n", "spi_sclk", "spi_mosi",
            "axis_tdata", "axis_tready", "axis_tvalid",
        )
        campos = [columna(lector.fieldnames, nombre) for nombre in nombres]
        bases = [10, 2, 2, 2, 16, 2, 2]
        muestras = []
        for fila in lector:
            if any(fila[campo] is None for campo in campos):
                raise ValueError(f"Fila CSV incompleta en línea {lector.line_num}")
            if fila[campos[0]].strip().lower().startswith("radix"):
                for posicion, campo in enumerate(campos):
                    radix = fila[campo].strip().upper().split()[-1:]
                    if radix and radix[0] in RADICES:
                        bases[posicion] = RADICES[radix[0]]
                continue
            try:
                muestra = Muestra(*(valor(fila[campo], base) for campo, base in zip(campos, bases)))
            except ValueError as error:
                raise ValueError(f"Valor inválido en línea {lector.line_num}: {error}") from error
            if any(bit not in (0, 1) for bit in (
                muestra.cs_n, muestra.sclk, muestra.mosi, muestra.tready, muestra.tvalid,
            )):
                raise ValueError(f"Probe de un bit inválida en muestra {muestra.indice}")
            if not 0 <= muestra.tdata <= 0xFFFFFFFF:
                raise ValueError(f"TDATA fuera de 32 bits en muestra {muestra.indice}")
            if muestras and muestra.indice != muestras[-1].indice + 1:
                raise ValueError(f"Muestras discontinuas en índice {muestra.indice}")
            muestras.append(muestra)
    if not muestras:
        raise ValueError("CSV sin muestras")
    return muestras


def decodificar_trama(inicio, fin, subidas, bajadas):
    if len(subidas) != 8 or len(bajadas) != 8:
        raise ValueError(
            f"CS en {inicio}: {len(subidas)} subidas y {len(bajadas)} bajadas, se esperan 8 de cada tipo"
        )
    for bit, ((subida, _), bajada) in enumerate(zip(subidas, bajadas)):
        subida_esperada = inicio + (2 * bit + 1) * SEMIPERIODO
        if subida != subida_esperada or bajada != subida_esperada + SEMIPERIODO:
            raise ValueError(f"SCLK fuera del período previsto en trama de la muestra {inicio}")
    hold = fin - bajadas[-1]
    if hold != SEMIPERIODO:
        raise ValueError(f"CS en {inicio}: retención de {hold} ciclos, se esperan {SEMIPERIODO}")
    byte = 0
    for _, bit in subidas:
        byte = (byte << 1) | bit
    bits = "".join(str(bit) for _, bit in subidas)
    print(
        f"CS {inicio}–{fin}: {byte:02X} ({bits}), 8 subidas + 8 bajadas, "
        f"setup/hold {SEMIPERIODO}/{hold} ciclos, CS activo {fin - inicio} ciclos"
    )
    return byte


def decodificar(muestras, estricto):
    bytes_spi = []
    inicio = None
    subidas = []
    bajadas = []
    anterior = muestras[0]
    recorte_inicial = anterior.cs_n == 0
    if recorte_inicial:
        print("El CSV empieza dentro de una trama")
    if anterior.cs_n and anterior.sclk:
        raise ValueError(f"SCLK alto en reposo en muestra {anterior.indice}")
    for muestra in muestras[1:]:
        if muestra.cs_n and muestra.sclk:
            raise ValueError(f"SCLK alto en reposo en muestra {muestra.indice}")
        if anterior.cs_n and not muestra.cs_n:
            if muestra.sclk:
                raise ValueError(f"SCLK alto al activar CS en muestra {muestra.indice}")
            inicio = muestra.indice
            subidas.clear()
            bajadas.clear()
        if inicio is not None and not muestra.cs_n and muestra.sclk != anterior.sclk:
            if muestra.sclk:
                subidas.append((muestra.indice, muestra.mosi))
            else:
                bajadas.append(muestra.indice)
        if inicio is not None and muestra.cs_n:
            bytes_spi.append(decodificar_trama(inicio, muestra.indice, subidas, bajadas))
            inicio = None
        anterior = muestra
    recorte_final = anterior.cs_n == 0
    if recorte_final:
        print("El CSV termina dentro de una trama")
    if estricto and (recorte_inicial or recorte_final):
        raise ValueError("La captura estricta requiere CS inactivo en ambos límites")
    return bytes_spi


def byte_hex(texto):
    if not re.fullmatch(r"(?:0x)?[0-9A-Fa-f]{2}", texto, re.IGNORECASE):
        raise argparse.ArgumentTypeError(f"Byte hexadecimal inválido: {texto}")
    return int(texto, 16)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", help="CSV exportado por Vivado ILA")
    parser.add_argument("--expect", nargs="+", type=byte_hex, required=True, metavar="BYTE")
    parser.add_argument("--strict", action="store_true", help="Requiere que ambos límites tengan CS inactivo")
    args = parser.parse_args()
    try:
        muestras = leer_muestras(args.csv)
        for muestra in muestras:
            if muestra.tvalid and muestra.tready:
                print(f"AXIS {muestra.indice}: TDATA=0x{muestra.tdata:08X}")
        observado = decodificar(muestras, args.strict)
        if observado != args.expect:
            esperados = " ".join(f"{byte:02X}" for byte in args.expect)
            recibidos = " ".join(f"{byte:02X}" for byte in observado)
            raise ValueError(f"SPI esperado {esperados}, observado [{recibidos}]")
        frecuencia_spi = RELOJ_PL_HZ // (2 * SEMIPERIODO)
        print(f"PASS: tramas completas = {len(observado)}, SCLK nominal {frecuencia_spi} Hz")
    except (OSError, ValueError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
