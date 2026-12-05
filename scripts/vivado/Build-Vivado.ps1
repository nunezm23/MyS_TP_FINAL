[CmdletBinding()]
param(
    [string]$Vivado = 'C:\Xilinx\Vivado\2018.3\bin\vivado.bat',
    [string]$BoardRepository = (Join-Path $PSScriptRoot '..\..\build\boards'),
    [string]$WorkDirectory,
    [ValidateSet(4096, 8192)]
    [int]$IlaDepth = 8192
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$build = Join-Path $root 'build\vivado'
$runId = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)
if (-not $WorkDirectory) {
    $WorkDirectory = $build
}
$run = [IO.Path]::GetFullPath((Join-Path $WorkDirectory $runId))
New-Item -ItemType Directory -Path $run -Force | Out-Null
$evidence = Join-Path $root "results\evidence\phase2\$runId"
New-Item -ItemType Directory -Path $evidence -Force | Out-Null
$board = & (Join-Path $PSScriptRoot 'Get-DigilentBoard.ps1') -BoardRepository $BoardRepository
$entry = Join-Path $PSScriptRoot 'create_project.tcl'
$arguments = @('-mode', 'batch', '-notrace', '-source', $entry, '-log', 'vivado.log',
    '-journal', 'vivado.jou', '-tclargs', $root, $run, $board, $IlaDepth)
@(
    "Ejecutable: $Vivado"
    "Directorio: $run"
    "Argumentos: $($arguments | ConvertTo-Json -Compress)"
) | Set-Content -LiteralPath (Join-Path $evidence 'command.txt')

Push-Location -LiteralPath $run
try {
    & $Vivado @arguments 2>&1 | Tee-Object -FilePath (Join-Path $run 'console.log')
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}

"VivadoExitCode=$code" | Set-Content -LiteralPath (Join-Path $evidence 'exit.txt')
foreach ($name in 'vivado.log', 'vivado.jou', 'console.log') {
    $file = Join-Path $run $name
    if (Test-Path -LiteralPath $file) {
        Copy-Item -LiteralPath $file -Destination $evidence
    }
}
$export = Join-Path $run 'export'
if (Test-Path -LiteralPath $export) {
    Get-ChildItem -LiteralPath $export -File |
        Where-Object Extension -In '.rpt', '.log' |
        Copy-Item -Destination $evidence
}
if ($code -ne 0 -or -not (Select-String -Quiet -LiteralPath (Join-Path $run 'console.log') -Pattern '^VIVADO_BUILD_COMPLETE ')) {
    throw "La fase 2 no cumplio la compilacion. Consulte $evidence y las ejecuciones en $run."
}

$latest = Join-Path $build 'latest'
New-Item -ItemType Directory -Path $latest -Force | Out-Null
$names = 'system.bit', 'system.ltx', 'system.hdf'
$hdf = [IO.Compression.ZipFile]::OpenRead((Join-Path $export 'system.hdf'))
try {
    $psInit = @($hdf.Entries | Where-Object Name -eq 'ps7_init.tcl')
    $embeddedBit = @($hdf.Entries | Where-Object Name -Like '*.bit')
    if ($psInit.Count -ne 1 -or $embeddedBit.Count -ne 1) {
        throw 'HDF incompleto. Se requiere un ps7_init.tcl y un bitstream.'
    }
    $stream = $embeddedBit[0].Open()
    try {
        $embeddedHash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
    } finally {
        $stream.Dispose()
    }
    if ($embeddedHash -ne (Get-FileHash -LiteralPath (Join-Path $export 'system.bit') -Algorithm SHA256).Hash) {
        throw 'El bitstream interno del HDF no coincide con system.bit.'
    }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($psInit[0], (Join-Path $export 'ps7_init.tcl'), $false)
    $names += 'ps7_init.tcl'
} finally {
    $hdf.Dispose()
}
foreach ($name in $names) {
    Copy-Item -LiteralPath (Join-Path $export $name) -Destination $latest -Force
}
$hashes = foreach ($name in $names) {
    $hash = Get-FileHash -LiteralPath (Join-Path $latest $name) -Algorithm SHA256
    "$($hash.Hash)  $name"
}
$hashes | Set-Content -LiteralPath (Join-Path $evidence 'sha256.txt')
Copy-Item -LiteralPath (Join-Path $evidence 'sha256.txt') -Destination $latest -Force
$run | Set-Content -LiteralPath (Join-Path $latest 'run.txt')
"FASE_2_PASS ILA=$IlaDepth ARTIFACTS=$latest EVIDENCE=$evidence"
