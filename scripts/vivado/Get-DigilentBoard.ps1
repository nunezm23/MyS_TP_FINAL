[CmdletBinding()]
param(
    [string]$BoardRepository = (Join-Path $PSScriptRoot '..\..\build\boards')
)

$ErrorActionPreference = 'Stop'
$manifest = Join-Path $PSScriptRoot '..\..\results\evidence\vivado\board_sources.txt'
$boardDirectory = Join-Path $BoardRepository 'arty-z7-10\A.0'
New-Item -ItemType Directory -Path $boardDirectory -Force | Out-Null

$sources = @(Get-Content -LiteralPath $manifest | Where-Object { $_ -match '^[0-9A-F]{64} https://' })
if ($sources.Count -ne 3) {
    throw 'Se requieren tres archivos Digilent en el manifiesto de fase 0.'
}
foreach ($source in $sources) {
    $expectedHash, $url = $source -split ' ', 2
    $name = [IO.Path]::GetFileName(([uri]$url).AbsolutePath)
    $destination = Join-Path $boardDirectory $name
    if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
        $download = "$destination.download"
        Invoke-WebRequest -Uri $url -OutFile $download -TimeoutSec 30
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $expectedHash) {
            throw "SHA-256 incorrecto en la descarga de $name."
        }
        Move-Item -LiteralPath $download -Destination $destination
    }
    if ((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ne $expectedHash) {
        throw "SHA-256 incorrecto en $destination."
    }
    Write-Host "$name SHA-256 $expectedHash"
}

(Resolve-Path -LiteralPath $BoardRepository).Path
