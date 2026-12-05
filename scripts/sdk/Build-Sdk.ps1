[CmdletBinding()]
param(
    [string]$SdkRoot = 'C:\Xilinx\SDK\2018.3',
    [string]$Hdf,
    [string]$WorkDirectory = [IO.Path]::GetTempPath()
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (!$Hdf) { $Hdf = Join-Path $repo 'build\vivado\latest\system.hdf' }
$Hdf = (Resolve-Path -LiteralPath $Hdf).Path
$xsct = Join-Path $SdkRoot 'bin\xsct.bat'
$arm = Join-Path $SdkRoot 'gnu\aarch32\nt\gcc-arm-none-eabi\bin'
$runId = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)
$work = Join-Path $WorkDirectory ("mys-s-" + $runId.Substring($runId.Length - 6))
$workspace = Join-Path $work 'ws'
$evidence = Join-Path $repo "results\evidence\phase3\$runId"
New-Item -ItemType Directory -Path $work, $evidence | Out-Null
$entry = Join-Path $PSScriptRoot 'build_software.tcl'
$sources = Join-Path $repo 'software'
$command = @(
    "EXECUTABLE=$xsct"
    "WORKING_DIRECTORY=$work"
    "ARGUMENTS=$(@($entry, $Hdf, $workspace, $sources) | ConvertTo-Json -Compress)"
)
$command | Set-Content -LiteralPath (Join-Path $evidence 'command.txt')
$inputs = @($Hdf, $entry, $MyInvocation.MyCommand.Path)
$inputs += @(Get-ChildItem -LiteralPath $sources -File | ForEach-Object FullName)
$inputs | Get-FileHash -Algorithm SHA256 | ForEach-Object { "$($_.Hash)  $($_.Path)" } |
    Set-Content -LiteralPath (Join-Path $evidence 'input-sha256.txt')
$log = Join-Path $evidence 'xsct.log'
Push-Location -LiteralPath $work
try {
    & $xsct $entry $Hdf $workspace $sources *> $log
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}
"XSCT_EXIT=$code" | Set-Content -LiteralPath (Join-Path $evidence 'status.txt')
$elf = Join-Path $workspace 'mys_app\Debug\mys_app.elf'
$marker = '^MYS_SDK_BUILD_OK='
if ($code -ne 0 -or !(Select-String -Quiet -LiteralPath $log -Pattern $marker) -or
    !(Test-Path -LiteralPath $elf -PathType Leaf)) {
    Get-Content -LiteralPath $log -Tail 25
    throw "SDK no generó un ELF nuevo. Revisar $log"
}
$bsp = Join-Path $workspace 'mys_bsp\ps7_cortexa9_0\include'
$definitions = Join-Path $bsp 'xparameters.h'
$required = @(
    @{File = $definitions; Pattern = '^\s*#define\s+XPAR_AXI_FIFO_0_DEVICE_ID\s+\S+'}
    @{File = $definitions; Pattern = '^\s*#define\s+XPAR_PS7_UART_0_DEVICE_ID\s+\S+'}
    @{File = (Join-Path $bsp 'xllfifo.h'); Pattern = 'XLlFfio_LookupConfig\('}
    @{File = (Join-Path $bsp 'xuartps.h'); Pattern = 'XUartPs_Recv\('}
)
foreach ($check in $required) {
    $match = Select-String -LiteralPath $check.File -Pattern $check.Pattern
    if (!$match) { throw "No se verificó $($check.Pattern) en $($check.File)" }
    $match | ForEach-Object { "$([IO.Path]::GetFileName($_.Path)):$($_.LineNumber) $($_.Line)" } |
        Add-Content -LiteralPath (Join-Path $evidence 'bsp-api.txt')
}
$header = & (Join-Path $arm 'arm-none-eabi-readelf.exe') -h -A $elf
$code = $LASTEXITCODE
$header | Set-Content -LiteralPath (Join-Path $evidence 'elf-header.txt')
if ($code -ne 0 -or ($header -join [Environment]::NewLine) -notmatch '(?s)Class:\s+ELF32.*Type:\s+EXEC.*Machine:\s+ARM') {
    throw 'El ELF no es un ejecutable ELF32 ARM.'
}
$symbols = & (Join-Path $arm 'arm-none-eabi-nm.exe') $elf
$code = $LASTEXITCODE
$symbols | Set-Content -LiteralPath (Join-Path $evidence 'elf-symbols.txt')
foreach ($symbol in 'main','spi_axis_send','XLlFfio_LookupConfig','XUartPs_Recv') {
    if ($code -ne 0 -or !($symbols -match "\s[Tt]\s+$symbol$")) {
        throw "El ELF carece del símbolo $symbol."
    }
}
$latest = Join-Path $repo 'build\sdk\latest'
New-Item -ItemType Directory -Path $latest -Force | Out-Null
$artifact = Join-Path $latest 'mys_app.elf'
Copy-Item -LiteralPath $elf -Destination $artifact -Force
$elfHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $artifact).Hash
$hdfHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Hdf).Hash
@(
    "$elfHash  mys_app.elf"
    "$hdfHash  system.hdf"
) | Set-Content -LiteralPath (Join-Path $latest 'sha256.txt')
Copy-Item -LiteralPath (Join-Path $latest 'sha256.txt') -Destination $evidence
"PHASE3_SDK=PASS" | Add-Content -LiteralPath (Join-Path $evidence 'status.txt')
"PHASE3_SDK=PASS ELF=$artifact EVIDENCE=$evidence"
