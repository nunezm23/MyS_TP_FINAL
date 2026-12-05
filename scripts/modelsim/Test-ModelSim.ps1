# Ejecutar con PowerShell nativo para permitir el arranque de ModelSim 2020.1.
param(
  [string]$ModelSimBin = 'C:\intelFPGA\20.1\modelsim_ase\win32aloem',
  [ValidateRange(1, 600)]
  [int]$TimeoutSeconds = 60
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$runId = (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$workDir = Join-Path ([IO.Path]::GetTempPath()) "mys-ms-$runId"
$evidenceDir = Join-Path $repo "results/phase1/runs/$runId"
New-Item -ItemType Directory -Path $workDir, $evidenceDir | Out-Null
Write-Output "EVIDENCE_DIR=$evidenceDir"
$commandLog = Join-Path $evidenceDir 'commands.txt'
Set-Content -LiteralPath $commandLog -Value @(
  "WORK_DIR=$workDir"
  "POWERSHELL=$($PSVersionTable.PSVersion)"
  "TIMEOUT_SECONDS=$TimeoutSeconds"
)
$status = 'FAIL'

function Invoke-ModelSimStep {
  param(
    [string]$Name,
    [string]$Tool,
    [string[]]$ToolArguments,
    [int]$ExpectedExit = 0
  )

  $exe = Join-Path $ModelSimBin "$Tool.exe"
  $argsJson = ConvertTo-Json -InputObject $ToolArguments -Compress
  Add-Content -LiteralPath $commandLog -Value "$Name $exe $argsJson"
  $info = [Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $exe
  $info.WorkingDirectory = $workDir
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  foreach ($argument in $ToolArguments) {
    $info.ArgumentList.Add($argument)
  }
  $process = [Diagnostics.Process]::new()
  $process.StartInfo = $info

  try {
    if (-not $process.Start()) {
      throw "No arrancó $exe"
    }
    $outTask = $process.StandardOutput.ReadToEndAsync()
    $errTask = $process.StandardError.ReadToEndAsync()
    $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
    if ($timedOut) {
      $process.Kill($true)
      $process.WaitForExit()
    }

    $stdout = $outTask.GetAwaiter().GetResult()
    $stderr = $errTask.GetAwaiter().GetResult()
    Set-Content -LiteralPath (Join-Path $evidenceDir "$Name.stdout.log") -Value $stdout -NoNewline
    Set-Content -LiteralPath (Join-Path $evidenceDir "$Name.stderr.log") -Value $stderr -NoNewline
    Add-Content -LiteralPath $commandLog -Value "$Name EXIT=$($process.ExitCode) EXPECTED=$ExpectedExit TIMEOUT=$timedOut"
    if ($timedOut -or $process.ExitCode -ne $ExpectedExit) {
      throw "$Name exit=$($process.ExitCode) esperado=$ExpectedExit timeout=$timedOut"
    }
    return $stdout + [Environment]::NewLine + $stderr
  } catch {
    Add-Content -LiteralPath $commandLog -Value "$Name ERROR=$($_.Exception.Message)"
    throw
  } finally {
    $process.Dispose()
  }
}

function Invoke-Simulation {
  param(
    [string]$Name,
    [string]$Top,
    [string]$Budget,
    [string[]]$Generics = @(),
    [string[]]$Markers = @(),
    [string]$ExpectedFailure
  )

  $arguments = @('-c', '-t', '1ps', '-modelsimini', 'modelsim.ini',
    '-l', "$Name.transcript", '-wlf', "$Name.wlf") + $Generics + @(
    "work.$Top", '-do', "set top $Top; set budget $Budget; do run_case.do")
  $expectedExit = if ($ExpectedFailure) { 2 } else { 0 }
  $log = Invoke-ModelSimStep -Name $Name -Tool 'vsim' -ToolArguments $arguments -ExpectedExit $expectedExit
  $failures = @($log -split '\r?\n' | Where-Object { $_ -match '\*\*\s+(Failure|Error|Fatal):' })

  if ($ExpectedFailure) {
    if ($failures.Count -ne 1 -or -not $failures[0].Contains($ExpectedFailure) -or
        $log -match 'BATCH_COMPLETE|UNIT_PASS') {
      throw "$Name no produjo únicamente el fallo esperado $ExpectedFailure"
    }
  } else {
    if ($failures.Count -ne 0 -or -not $log.Contains('BATCH_COMPLETE')) {
      throw "$Name sin cierre correcto de la simulación"
    }
    foreach ($marker in $Markers) {
      if (-not $log.Contains($marker)) {
        throw "$Name sin marcador esperado $marker"
      }
    }
    foreach ($file in @("$Name.wlf", "$Name.transcript")) {
      if ((Get-Item -LiteralPath (Join-Path $workDir $file)).Length -eq 0) {
        throw "Evidencia vacía $file"
      }
    }
  }

  $result = "$Name OK exit=$expectedExit"
  if ($ExpectedFailure) {
    $result += " assertion=$ExpectedFailure"
  }
  Add-Content -LiteralPath $commandLog -Value $result
  Write-Output $result
}

try {
  $requiredHashes = @{
    'rtl/spi_master.vhd' = '7C243FC5073A66F177120F787A85EE6AE8DEC3156BD61DE1214B53C5E15BA7CF'
    'tb/tb_spi_master.vhd' = '4F83F9DBFF978370E4ADED74506B83F756C03ED24AA3ABEB22699029954907AB'
  }
  $sources = @('rtl/spi_master.vhd', 'rtl/axis_adapter.vhd', 'rtl/axis_to_spi.vhd',
    'tb/tb_spi_master.vhd', 'tb/tb_axis_adapter.vhd', 'tb/tb_axis_to_spi.vhd')
  foreach ($relative in $sources + @('scripts/modelsim/run_case.do', 'scripts/modelsim/Test-ModelSim.ps1')) {
    $source = Join-Path $repo $relative
    $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    Add-Content -LiteralPath (Join-Path $evidenceDir 'source-hashes.txt') -Value "$hash  $relative"
    if ($requiredHashes.ContainsKey($relative) -and $hash -ne $requiredHashes[$relative]) {
      throw "SHA-256 CLP distinto del original en $relative"
    }
    Copy-Item -LiteralPath $source -Destination $workDir
  }

  $vsimVersion = Invoke-ModelSimStep -Name 'vsim_version' -Tool 'vsim' -ToolArguments @('-version')
  $vcomVersion = Invoke-ModelSimStep -Name 'vcom_version' -Tool 'vcom' -ToolArguments @('-version')
  if ($vsimVersion -notmatch 'INTEL FPGA STARTER EDITION vsim 2020\.1\b' -or
      $vcomVersion -notmatch 'vcom 2020\.1\b') {
    throw 'La versión de ModelSim no coincide con la especificación aprobada'
  }

  $null = Invoke-ModelSimStep -Name 'vmap_local' -Tool 'vmap' -ToolArguments @('-c')
  $null = Invoke-ModelSimStep -Name 'vlib_work' -Tool 'vlib' -ToolArguments @('work')
  $null = Invoke-ModelSimStep -Name 'vmap_work' -Tool 'vmap' -ToolArguments @('-modelsimini', 'modelsim.ini', 'work', 'work')
  $compileArgs = @('-modelsimini', 'modelsim.ini', '-93', '-work', 'work') +
    @($sources | ForEach-Object { Split-Path -Leaf $_ })
  $null = Invoke-ModelSimStep -Name 'compile_93' -Tool 'vcom' -ToolArguments $compileArgs

  foreach ($divider in @(2, 3, 7, 125, 65535)) {
    $full = $divider -in @(2, 125)
    $counts = if ($full) {
      'COUNTS accepted=75 completed=69 aborted=6 scenarios=20'
    } else {
      'COUNTS accepted=2 completed=2 aborted=0 scenarios=2'
    }
    $case = @{
      Name = "CLP_D$divider"
      Top = 'tb_spi_master'
      Budget = if ($full) { '2ms' } else { '30ms' }
      Generics = @("-gD=$divider", "-gFULL_SUITE=$($full.ToString().ToLowerInvariant())")
      Markers = @("UNIT_PASS D=$divider", $counts)
    }
    Invoke-Simulation @case
  }

  foreach ($divider in @(0, 1, 65536)) {
    $case = @{
      Name = "CLP_Invalid_D$divider"
      Top = 'tb_spi_master'
      Budget = '1us'
      Generics = @("-gD=$divider", '-gFULL_SUITE=false')
      ExpectedFailure = 'SPI_INVALID_DIVIDER'
    }
    Invoke-Simulation @case
  }
  $wrongByte = @{
    Name = 'CLP_Wrong_Expected'
    Top = 'tb_spi_master'
    Budget = '2ms'
    Generics = @('-gD=125', '-gFULL_SUITE=false', '-gWRONG_EXPECTED=true')
    ExpectedFailure = 'RX_EXPECTED_MISMATCH'
  }
  Invoke-Simulation @wrongByte

  Invoke-Simulation -Name 'Adapter' -Top 'tb_axis_adapter' -Budget '3us' -Markers @('ADAPTER_PASS accepted=3 started=3')
  $integration = @{
    Name = 'Integrated'
    Top = 'tb_axis_to_spi'
    Budget = '201us'
    Markers = @('INTEGRATION_PASS accepted=8 started=8 completed=7 aborted=1', 'SPI_FRAME byte=150 edges=8 cs_cycles=1700')
  }
  Invoke-Simulation @integration

  if ((Get-Item -LiteralPath (Join-Path $workDir 'Integrated.vcd')).Length -eq 0) {
    throw 'VCD integrado vacío'
  }
  $status = 'PASS'
} finally {
  Get-ChildItem -LiteralPath $workDir -File |
    Where-Object Extension -in '.transcript', '.wlf', '.vcd', '.do' |
    Copy-Item -Destination $evidenceDir
  Add-Content -LiteralPath $commandLog -Value "PHASE1_MODELSIM=$status"
  Write-Output "PHASE1_MODELSIM=$status"
}
