[CmdletBinding()]
param(
    [string]$Vivado = 'C:\Xilinx\Vivado\2018.3\bin\vivado.bat',
    [string]$Xsct = 'C:\Xilinx\SDK\2018.3\bin\xsct.bat',
    [string]$BoardSerial = '003017BE94D7A',
    [string]$ComPort = 'COM3'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$id = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$work = Join-Path ([IO.Path]::GetTempPath()) "mh-$($id.Substring(9))"
$out = Join-Path $repo "results\evidence\phase4\$id"
New-Item -ItemType Directory -Path $work,$out | Out-Null
$vivTcl = Join-Path $PSScriptRoot hardware.tcl
$xsTcl = Join-Path $PSScriptRoot run_ps.tcl
$hardware = Join-Path $repo 'build\vivado\latest'
$sdk = Join-Path $repo 'build\sdk\latest'
$bit = Join-Path $hardware system.bit
$ltx = Join-Path $hardware system.ltx
$hdf = Join-Path $hardware system.hdf
$elf = Join-Path $sdk mys_app.elf
$uartLog = Join-Path $out uart.txt
$commands = Join-Path $out commands.txt
$crlf = [Environment]::NewLine

foreach ($path in $bit,$ltx,$hdf,$elf,(Join-Path $hardware ps7_init.tcl)) {
    $digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash
    $entry = "$digest  $(Split-Path -Leaf $path)"
    if ($path -eq $elf -or $path -eq $hdf) {
        if ($entry -notin (Get-Content -LiteralPath (Join-Path $sdk sha256.txt))) {
            throw "Artefacto distinto del build SDK: $path"
        }
    }
    if ($path -ne $elf -and $entry -notin (Get-Content -LiteralPath (Join-Path $hardware sha256.txt))) {
        throw "Artefacto distinto del build Vivado: $path"
    }
    Add-Content -LiteralPath (Join-Path $out sha256.txt) -Value $entry
    Copy-Item -LiteralPath $path -Destination $work
}
$bit = Join-Path $work system.bit
$ltx = Join-Path $work system.ltx
$hdf = Join-Path $work system.hdf
$elf = Join-Path $work mys_app.elf
$usbSerial = $BoardSerial.Substring(0,$BoardSerial.Length - 1)
$pnpPattern = '*+' + $usbSerial + 'B\*'
$device = @(Get-PnpDevice -PresentOnly -Class Ports | Where-Object {
    $_.FriendlyName -like "*($ComPort)" -and $_.InstanceId -like $pnpPattern
})
if ($device.Count -ne 1) { throw "No se identificó el UART de la placa en $ComPort." }
"COM=$ComPort ID=$($device[0].InstanceId) 115200 8N1" | Set-Content -LiteralPath $uartLog
Write-Output "EVIDENCE_DIR=$out"

function Get-VivadoArgs([string]$case, [string[]]$action) {
    @('-mode','batch','-notrace','-source',$vivTcl,'-log',(Join-Path $out "$case.log"),
       '-journal',(Join-Path $out "$case.jou"),'-tclargs') + $action
}
function Invoke-PsAction([string]$action) {
    $log = Join-Path $out "ps_$action.log"
    "XSCT $action $hdf $elf" | Add-Content -LiteralPath $commands
    & $Xsct $xsTcl $action 'TCP:localhost:3121' $hdf $elf *> $log
    if ($LASTEXITCODE -ne 0 -or !(Select-String -LiteralPath $log -Quiet -Pattern "^MYS_PS_OK=$action$")) {
        Get-Content -LiteralPath $log -Tail 20
        throw "XSCT falló en $action."
    }
}
function Wait-Uart([string]$needle) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $received = ''
    while (!$received.Contains($needle) -and $timer.Elapsed.TotalSeconds -lt 8) {
        $received += $port.ReadExisting()
        Start-Sleep -Milliseconds 30
    }
    Add-Content -LiteralPath $uartLog -Value $received -NoNewline
    if (!$received.Contains($needle)) { throw "UART no mostró '$needle'. Ver $uartLog" }
    return $received
}
function Send-Uart([string]$value) {
    Add-Content -LiteralPath $uartLog -Value "$crlf[PC] $value$crlf" -NoNewline
    $port.Write($value + $crlf)
}
function Invoke-Capture([string]$case, [string]$trigger, [scriptblock]$send) {
    $prefix = Join-Path $out $case
    $toolArgs = Get-VivadoArgs $case @('capturar',$BoardSerial,$bit,$ltx,$prefix,'8192','256',$trigger)
    "VIVADO $($toolArgs | ConvertTo-Json -Compress)" | Add-Content -LiteralPath $commands
    $job = Start-ThreadJob -ArgumentList $Vivado,$work,$prefix,(,$toolArgs) -ScriptBlock {
        param($tool, $cwd, $prefix, $argArray)
        Set-Location -LiteralPath $cwd
        $arguments = @($argArray | ForEach-Object { $_ })
        & $tool @arguments *> "$prefix.console.txt"
        $LASTEXITCODE
    }
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (!(Test-Path -LiteralPath "$prefix.armed") -and
               $job.State -in 'NotStarted','Running' -and $timer.Elapsed.TotalSeconds -lt 40) {
            Start-Sleep -Milliseconds 150
        }
        if (!(Test-Path -LiteralPath "$prefix.armed")) {
            Get-Content -LiteralPath "$prefix.console.txt" -Tail 20 -ErrorAction SilentlyContinue
            throw "ILA no armó $case."
        }
        & $send
        if (!(Wait-Job -Job $job -Timeout 65) -or (Receive-Job -Job $job) -ne 0 -or
            !(Test-Path -LiteralPath "$prefix.csv")) {
            Get-Content -LiteralPath "$prefix.console.txt" -Tail 20 -ErrorAction SilentlyContinue
            throw "Captura incompleta: $case."
        }
        Write-Output "CAPTURE_OK=$case"
    } finally {
        if ($job.State -in 'NotStarted','Running') { Stop-Job -Job $job }
        Remove-Job -Job $job
    }
}
function Confirm-Menu([int]$count) {
    $uart = Wait-Uart '> '
    if (!$uart.Contains("AXIS TX complete ($count bytes)")) { throw "UART no confirmó $count byte(s)." }
    return $uart
}

function Test-HardwareServer {
    $socket = [Net.Sockets.TcpClient]::new()
    try {
        $socket.Connect('127.0.0.1',3121)
        return $true
    } catch {
        return $false
    } finally {
        $socket.Dispose()
    }
}

Push-Location -LiteralPath $work
$port = [System.IO.Ports.SerialPort]::new($ComPort,115200,'None',8,'One')
$server = $null
try {
    if (!(Test-HardwareServer)) {
        $serverBat = Join-Path (Split-Path -Parent $Vivado) 'hw_server.bat'
        $serverLog = Join-Path $out 'hw_server.log'
        $serverArguments = '/d /s /c ""' + $serverBat + '""'
        $server = Start-Process -FilePath $env:ComSpec -ArgumentList $serverArguments `
            -WorkingDirectory $work -WindowStyle Hidden -RedirectStandardOutput $serverLog `
            -RedirectStandardError (Join-Path $out 'hw_server.stderr.log') -PassThru
        for ($attempt = 0; $attempt -lt 40 -and !(Test-HardwareServer); ++$attempt) {
            Start-Sleep -Milliseconds 250
        }
        if (!(Test-HardwareServer)) { throw "Hardware Server no abrió el puerto 3121. Ver $serverLog" }
    }
    $program = Get-VivadoArgs 'program' @('programar',$BoardSerial,$bit,$ltx)
    "VIVADO $($program | ConvertTo-Json -Compress)" | Add-Content -LiteralPath $commands
    & $Vivado @program *> (Join-Path $out 'program.console.txt')
    if ($LASTEXITCODE -ne 0 -or !(Select-String -LiteralPath (Join-Path $out program.log) -Quiet -Pattern '^MYS_HW_OK=programar$')) {
        Get-Content -LiteralPath (Join-Path $out 'program.console.txt') -Tail 20
        throw 'La programación JTAG falló.'
    }
    Invoke-PsAction prepare
    $port.Open()
    $port.DiscardInBuffer()
    Invoke-Capture 'automatico' '000000A5' {
        Invoke-PsAction run
        if (!(Confirm-Menu 4).Contains('Startup test: A5 3C 42 96')) { throw 'Falta la secuencia de arranque.' }
    }
    Invoke-Capture 'hex96' 'cs' {
        Send-Uart 2
        $null = Wait-Uart 'Two hexadecimal digits: '
        Send-Uart 96
        $null = Confirm-Menu 1
    }
    foreach ($segment in @(@('hello_1','00000048'),@('hello_2','0000004F'))) {
        Invoke-Capture $segment[0] $segment[1] {
            Send-Uart 3
            $null = Wait-Uart 'ASCII string (1-32 characters): '
            Send-Uart HELLO
            $null = Confirm-Menu 5
        }
    }
    "CAPTURES_OK EVIDENCE=$out"
} finally {
    $port.Dispose()
    if ($server) {
        if (!$server.HasExited) { $server.Kill($true) }
        $server.Dispose()
    }
    Pop-Location
}
