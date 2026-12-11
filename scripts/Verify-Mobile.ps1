[CmdletBinding()]
param(
    [string] $FlutterSdkRoot,
    [ValidateSet('All', 'Toolchain', 'FlutterChecks', 'FlutterTests', 'IosBuild', 'SimulatorBoot', 'SimulatorReady', 'NativeTests', 'UiCapture')]
    [string] $Phase = 'All',
    [string] $RepositoryRoot,
    [switch] $BuildIosSimulator
)

$ErrorActionPreference = 'Stop'
if ($BuildIosSimulator -and $Phase -ne 'All') {
    throw '-BuildIosSimulator is supported only with the default All phase.'
}

if ([string]::IsNullOrWhiteSpace($RepositoryRoot)) {
    # This default is correct when this candidate replaces scripts/Verify-Mobile.ps1.
    $RepositoryRoot = Split-Path -Parent $PSScriptRoot
}
$repositoryRoot = [System.IO.Path]::GetFullPath($RepositoryRoot)
$mobileRoot = Join-Path $repositoryRoot 'apps/mobile'
$toolchainPath = Join-Path $mobileRoot 'tool/toolchain.json'
$toolchain = Get-Content -LiteralPath $toolchainPath -Raw | ConvertFrom-Json
$expectedFlutterVersion = $toolchain.flutter.version
$runToken = if ($env:GITHUB_RUN_ID) {
    "$($env:GITHUB_RUN_ID)-$($env:GITHUB_RUN_ATTEMPT)"
}
else {
    "local-$PID"
}
$runStateRoot = Join-Path $repositoryRoot 'artifacts/mobile/phase-state'
$doctorStatePath = Join-Path $runStateRoot 'doctor-status.json'
$simulatorStatePath = Join-Path $runStateRoot 'simulator-status.json'
# IosBuild compiles app, extensions and test bundle once into this folder; NativeTests and
# UiCapture use these products instead of building again.
$iosDerivedDataPath = Join-Path $repositoryRoot 'artifacts/mobile/ios-derived-data'
$simulatorAppPath = Join-Path $iosDerivedDataPath 'Build/Products/Debug-iphonesimulator/Runner.app'

if ([string]::IsNullOrWhiteSpace($FlutterSdkRoot)) {
    if (-not [string]::IsNullOrWhiteSpace($env:GAINER_FLUTTER_SDK_ROOT)) {
        $FlutterSdkRoot = $env:GAINER_FLUTTER_SDK_ROOT
    }
    else {
        $FlutterSdkRoot = Join-Path $repositoryRoot "artifacts/flutter-sdk/$expectedFlutterVersion/flutter"
    }
}

$flutterCommand = Join-Path $FlutterSdkRoot 'bin/flutter.bat'
$dartCommand = Join-Path $FlutterSdkRoot 'bin/dart.bat'
if ($IsMacOS -or $IsLinux) {
    $flutterCommand = Join-Path $FlutterSdkRoot 'bin/flutter'
    $dartCommand = Join-Path $FlutterSdkRoot 'bin/dart'
}

function Write-PhaseStart {
    param([string] $Name)
    $script:CurrentPhase = $Name
    $script:PhaseTimer = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Information "PHASE START name=$Name utc=$([DateTime]::UtcNow.ToString('o'))" -InformationAction Continue
}

function Write-PhaseEnd {
    param([string] $Name)
    $script:PhaseTimer.Stop()
    Write-Information "PHASE END name=$Name utc=$([DateTime]::UtcNow.ToString('o')) elapsed_seconds=$([Math]::Round($script:PhaseTimer.Elapsed.TotalSeconds, 2))" -InformationAction Continue
    $script:CurrentPhase = $null
}

function Invoke-Phase {
    param([string] $Name, [scriptblock] $Action)
    Write-PhaseStart $Name
    try {
        & $Action
    }
    finally {
        Write-PhaseEnd $Name
    }
}

function Invoke-Checked {
    param([string] $Executable, [string[]] $Arguments)
    $label = "$Executable $($Arguments -join ' ')"
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Information "COMMAND START phase=$script:CurrentPhase utc=$([DateTime]::UtcNow.ToString('o')) command=$label" -InformationAction Continue
    & $Executable @Arguments
    $exitCode = $LASTEXITCODE
    $timer.Stop()
    Write-Information "COMMAND END phase=$script:CurrentPhase utc=$([DateTime]::UtcNow.ToString('o')) elapsed_seconds=$([Math]::Round($timer.Elapsed.TotalSeconds, 2)) exit_code=$exitCode command=$label" -InformationAction Continue
    if ($exitCode -ne 0) {
        throw "Command failed ($exitCode): $label"
    }
}

function Stop-ManagedProcessTree {
    param([Parameter(Mandatory)][System.Diagnostics.Process] $Process)
    try { $Process.Kill($true) } catch { return $false }
    return $Process.WaitForExit(5000) -and $Process.HasExited
}

function Wait-ManagedOutputDrain {
    param([Parameter(Mandatory)][System.Threading.Tasks.Task[]] $Tasks, [int] $TimeoutMilliseconds = 3000)
    try { return [System.Threading.Tasks.Task]::WaitAll($Tasks, $TimeoutMilliseconds) }
    catch { return $false }
}

function Write-ManagedOutputPreview {
    param(
        [Parameter(Mandatory)][string] $Label,
        [AllowEmptyString()][string] $Stdout,
        [AllowEmptyString()][string] $Stderr,
        [int] $OutputPreviewLimit = 12000
    )
    foreach ($stream in @(@{ Name = 'STDOUT'; Text = $Stdout }, @{ Name = 'STDERR'; Text = $Stderr })) {
        if ($stream.Text) {
            $preview = [string]$stream.Text
            $wasTruncated = $preview.Length -gt $OutputPreviewLimit
            if ($wasTruncated) {
                $headLength = [int][Math]::Min(4000, [Math]::Floor($OutputPreviewLimit / 3))
                $tailLength = $OutputPreviewLimit - $headLength
                $preview = $preview.Substring(0, $headLength) +
                    "`n... output omitted; final process output follows ...`n" +
                    $preview.Substring($preview.Length - $tailLength)
            }
            Write-Information "MANAGED $($stream.Name) BEGIN label=$Label`n$preview" -InformationAction Continue
            if ($wasTruncated) { Write-Information "MANAGED $($stream.Name) TRUNCATED label=$Label original_characters=$($stream.Text.Length) limit=$OutputPreviewLimit" -InformationAction Continue }
            Write-Information "MANAGED $($stream.Name) END label=$Label" -InformationAction Continue
        }
    }
}

function New-ManagedProcess {
    param(
        [Parameter(Mandatory)][string] $Executable,
        [Parameter(Mandatory)][string[]] $Arguments,
        [string] $WorkingDirectory
    )
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $Executable
    if ($WorkingDirectory) {
        if (-not [System.IO.Path]::IsPathFullyQualified($WorkingDirectory) -or
            -not (Test-Path -LiteralPath $WorkingDirectory -PathType Container)) {
            throw "Managed process working directory must be an existing absolute directory: $WorkingDirectory"
        }
        $startInfo.WorkingDirectory = (Resolve-Path -LiteralPath $WorkingDirectory).Path
    }
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    foreach ($argument in $Arguments) { [void]$startInfo.ArgumentList.Add($argument) }
    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    return $process
}

function Get-OpenManagedReads {
    param([Parameter(Mandatory)][hashtable] $State)
    for ($index = 0; $index -lt 2; $index++) {
        if ($State.Open[$index]) { $State.Pending[$index] }
    }
}

function Update-ManagedStallClock {
    param([Parameter(Mandatory)][hashtable] $State, [AllowEmptyString()][string] $Line)
    if ($State.StallEnd.IsMatch($Line)) { $State.StallClock = $null }
    elseif ($State.StallStart.IsMatch($Line)) { $State.StallClock = [System.Diagnostics.Stopwatch]::StartNew() }
}

function Read-ReadyManagedLines {
    # Consumes every line already available on one stream; a null line marks its end.
    param([Parameter(Mandatory)][hashtable] $State, [Parameter(Mandatory)][int] $Index)
    while ($State.Open[$Index] -and $State.Pending[$Index].IsCompleted) {
        $line = $State.Pending[$Index].GetAwaiter().GetResult()
        if ($null -eq $line) {
            $State.Open[$Index] = $false
            return
        }
        [void]$State.Buffers[$Index].AppendLine($line)
        Update-ManagedStallClock $State $line
        $State.Pending[$Index] = $State.Readers[$Index].ReadLineAsync()
    }
}

function Wait-ManagedStreams {
    # Returns 'ended' when both streams closed, 'timeout' or 'stalled' otherwise.
    param(
        [Parameter(Mandatory)][hashtable] $State,
        [Parameter(Mandatory)][int] $TimeoutSeconds,
        [Parameter(Mandatory)][int] $StallTimeoutSeconds
    )
    while ($State.Open[0] -or $State.Open[1]) {
        if ($State.Timer.Elapsed.TotalSeconds -ge $TimeoutSeconds) { return 'timeout' }
        if ($null -ne $State.StallClock -and $State.StallClock.Elapsed.TotalSeconds -ge $StallTimeoutSeconds) { return 'stalled' }
        [void][System.Threading.Tasks.Task]::WaitAny([System.Threading.Tasks.Task[]]@(Get-OpenManagedReads $State), 250)
        Read-ReadyManagedLines $State 0
        Read-ReadyManagedLines $State 1
    }
    return 'ended'
}

function Complete-ManagedProcess {
    param(
        [Parameter(Mandatory)][System.Diagnostics.Process] $Process,
        [Parameter(Mandatory)][string] $Outcome,
        [Parameter(Mandatory)][double] $RemainingSeconds,
        [Parameter(Mandatory)][string] $Label
    )
    if ($Outcome -eq 'ended' -and $Process.WaitForExit([int][Math]::Max(1000, $RemainingSeconds * 1000))) {
        return @{ TimedOut = $false; Stalled = $false; TerminationConfirmed = $true }
    }
    $stalled = $Outcome -eq 'stalled'
    $reason = if ($stalled) { 'stalled' } else { 'timed out' }
    Write-Warning "Managed command $reason; terminating only its process tree: $Label"
    return @{ TimedOut = -not $stalled; Stalled = $stalled; TerminationConfirmed = (Stop-ManagedProcessTree $Process) }
}

function Invoke-ManagedProcessWithStallGuard {
    # Like Invoke-ManagedProcess, but reads output line by line so a known
    # waiting state (StallStartPattern) that is not resolved by a progress line
    # (StallEndPattern) within StallTimeoutSeconds ends the process tree early
    # and reports Stalled instead of consuming the whole budget.
    param(
        [Parameter(Mandatory)][string] $Executable,
        [Parameter(Mandatory)][string[]] $Arguments,
        [Parameter(Mandatory)][int] $TimeoutSeconds,
        [Parameter(Mandatory)][string] $Label,
        [Parameter(Mandatory)][regex] $StallStartPattern,
        [Parameter(Mandatory)][regex] $StallEndPattern,
        [Parameter(Mandatory)][int] $StallTimeoutSeconds,
        [int] $OutputPreviewLimit = 12000,
        [string] $WorkingDirectory
    )
    $process = New-ManagedProcess $Executable $Arguments $WorkingDirectory
    $state = @{
        Timer = [System.Diagnostics.Stopwatch]::StartNew()
        Buffers = @([System.Text.StringBuilder]::new(), [System.Text.StringBuilder]::new())
        Open = @($true, $true)
        StallStart = $StallStartPattern
        StallEnd = $StallEndPattern
        StallClock = $null
    }
    Write-Information "MANAGED COMMAND START utc=$([DateTime]::UtcNow.ToString('o')) label=$Label timeout_seconds=$TimeoutSeconds stall_timeout_seconds=$StallTimeoutSeconds" -InformationAction Continue
    try {
        if (-not $process.Start()) { throw "Could not start managed command '$Label'." }
        $state.Readers = @($process.StandardOutput, $process.StandardError)
        $state.Pending = @($state.Readers[0].ReadLineAsync(), $state.Readers[1].ReadLineAsync())
        $outcome = Wait-ManagedStreams $state $TimeoutSeconds $StallTimeoutSeconds
        $end = Complete-ManagedProcess $process $outcome ($TimeoutSeconds - $state.Timer.Elapsed.TotalSeconds) $Label
        $exited = $process.HasExited
        if ($exited) { [void]$process.WaitForExit(1000) }
        $drainTasks = @(Get-OpenManagedReads $state)
        $drainConfirmed = $drainTasks.Count -eq 0 -or (Wait-ManagedOutputDrain ([System.Threading.Tasks.Task[]]$drainTasks) 3000)
        $state.Timer.Stop()
        $outText = $state.Buffers[0].ToString()
        $errText = $state.Buffers[1].ToString()
        Write-ManagedOutputPreview $Label $outText $errText $OutputPreviewLimit
        $exitCode = if ($exited) { $process.ExitCode } else { $null }
        Write-Information "MANAGED COMMAND END utc=$([DateTime]::UtcNow.ToString('o')) label=$Label elapsed_seconds=$([Math]::Round($state.Timer.Elapsed.TotalSeconds, 2)) timed_out=$($end.TimedOut) stalled=$($end.Stalled) exit_code=$exitCode termination_confirmed=$($end.TerminationConfirmed) output_drained=$drainConfirmed" -InformationAction Continue
        return [pscustomobject]@{ TimedOut = $end.TimedOut; Stalled = $end.Stalled; ExitCode = $exitCode; TerminationConfirmed = $end.TerminationConfirmed; OutputDrained = $drainConfirmed; Stdout = $outText; Stderr = $errText }
    }
    finally { $process.Dispose() }
}

function Invoke-ManagedProcess {
    param(
        [Parameter(Mandatory)][string] $Executable,
        [Parameter(Mandatory)][string[]] $Arguments,
        [Parameter(Mandatory)][int] $TimeoutSeconds,
        [Parameter(Mandatory)][string] $Label,
        [switch] $SuppressOutputPreview,
        [int] $OutputPreviewLimit = 12000,
        [string] $WorkingDirectory
    )
    $process = New-ManagedProcess $Executable $Arguments $WorkingDirectory
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Information "MANAGED COMMAND START utc=$([DateTime]::UtcNow.ToString('o')) label=$Label timeout_seconds=$TimeoutSeconds" -InformationAction Continue
    try {
        if (-not $process.Start()) { throw "Could not start managed command '$Label'." }
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $completed = $process.WaitForExit($TimeoutSeconds * 1000)
        $timedOut = -not $completed
        $terminationConfirmed = $true
        if ($timedOut) {
            Write-Warning "Managed command timed out; terminating only its process tree: $Label"
            $terminationConfirmed = Stop-ManagedProcessTree $process
        }
        $exited = $process.HasExited
        if ($exited) { [void]$process.WaitForExit(1000) }
        $drainConfirmed = Wait-ManagedOutputDrain @($stdoutTask, $stderrTask) 3000
        $timer.Stop()
        $outText = if ($stdoutTask.IsCompleted) { $stdoutTask.GetAwaiter().GetResult() } else { '' }
        $errText = if ($stderrTask.IsCompleted) { $stderrTask.GetAwaiter().GetResult() } else { '' }
        if (-not $SuppressOutputPreview) {
            Write-ManagedOutputPreview $Label $outText $errText $OutputPreviewLimit
        }
        $exitCode = if ($exited) { $process.ExitCode } else { $null }
        Write-Information "MANAGED COMMAND END utc=$([DateTime]::UtcNow.ToString('o')) label=$Label elapsed_seconds=$([Math]::Round($timer.Elapsed.TotalSeconds, 2)) timed_out=$timedOut exit_code=$exitCode termination_confirmed=$terminationConfirmed output_drained=$drainConfirmed" -InformationAction Continue
        return [pscustomobject]@{ TimedOut = $timedOut; ExitCode = $exitCode; TerminationConfirmed = $terminationConfirmed; OutputDrained = $drainConfirmed; Stdout = $outText; Stderr = $errText }
    }
    finally { $process.Dispose() }
}

function Confirm-SimulatorInventoryMatch {
    param(
        [Parameter(Mandatory)] $Runtime,
        [Parameter(Mandatory)] $Device,
        [Parameter(Mandatory)][string] $Label,
        [Parameter(Mandatory)][string] $ExpectedRuntimeIdentifier,
        [Parameter(Mandatory)][string] $ExpectedName,
        [switch] $RequireBooted
    )
    Write-Information "SIMULATOR INVENTORY MATCH label=$Label runtime=$($Runtime.Name) name=$($Device.name) udid=$($Device.udid) state=$($Device.state) is_available=$($Device.isAvailable)" -InformationAction Continue
    if ([string]$Runtime.Name -ne $ExpectedRuntimeIdentifier -or [string]$Device.name -ne $ExpectedName -or $Device.isAvailable -ne $true) {
        throw "Exact simulator identity/availability check failed ($Label)."
    }
    if ($RequireBooted -and [string]$Device.state -ne 'Booted') { throw "Exact simulator is not Booted ($Label)." }
}

function Get-VerifiedSimulatorInventoryEntry {
    param(
        [Parameter(Mandatory)][string] $XcrunPath,
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][int] $TimeoutSeconds,
        [Parameter(Mandatory)][string] $Label,
        [string[]] $ExecutablePrefixArguments = @(),
        [Parameter(Mandatory)][string] $ExpectedRuntimeIdentifier,
        [Parameter(Mandatory)][string] $ExpectedName,
        [switch] $RequireBooted,
        [switch] $ReturnConfirmedTimeout
    )
    # Query only this simulator. Right after the first boot of a new device CoreSimulator stays busy for
    # minutes; listing every device then took over 90 s, listing one device about 20 s (measured on macos-15).
    $inventoryArguments = @($ExecutablePrefixArguments) + @('simctl', 'list', 'devices', $SimulatorId, '--json')
    $commandLabel = "$Label command=xcrun simctl list devices $SimulatorId --json"
    $query = Invoke-ManagedProcess $XcrunPath $inventoryArguments $TimeoutSeconds $commandLabel -SuppressOutputPreview
    if ($query.TimedOut -and $ReturnConfirmedTimeout -and $query.TerminationConfirmed -and $query.OutputDrained) {
        return [pscustomobject]@{ InventoryTimedOut = $true }
    }
    if ($query.TimedOut -or -not $query.TerminationConfirmed -or -not $query.OutputDrained -or $query.ExitCode -ne 0) { throw "Could not obtain simulator inventory ($Label)." }
    try { $inventory = $query.Stdout | ConvertFrom-Json } catch { throw "Simulator inventory was invalid JSON ($Label)." }
    foreach ($runtime in $inventory.devices.PSObject.Properties) {
        foreach ($device in $runtime.Value) {
            if ([string]$device.udid -ne $SimulatorId) { continue }
            Confirm-SimulatorInventoryMatch $runtime $device $Label $ExpectedRuntimeIdentifier $ExpectedName -RequireBooted:$RequireBooted
            return [pscustomobject]@{ RuntimeIdentifier = [string]$runtime.Name; Device = $device }
        }
    }
    return $null
}

function Assert-OwnedSimulatorRecord {
    param(
        [Parameter(Mandatory)][string] $StatePath,
        [Parameter(Mandatory)][string] $RunToken,
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][string] $SimulatorName,
        [Parameter(Mandatory)][string] $RuntimeIdentifier
    )
    if (-not (Test-Path -LiteralPath $StatePath -PathType Leaf)) { throw 'Owned simulator state record is missing; refusing boot retry.' }
    $record = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
    if ($record.runToken -ne $RunToken -or $record.owned -ne $true -or
        $record.simulatorId -ne $SimulatorId -or $record.simulatorName -ne $SimulatorName -or
        $record.runtimeIdentifier -ne $RuntimeIdentifier -or $SimulatorName -ne "Gainer-CI-$RunToken" -or
        $SimulatorId -notmatch '^[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$') {
        throw 'Simulator ownership record does not match this workflow run; refusing boot retry.'
    }
}

function Assert-BootPhaseWithinBudget {
    param(
        [Parameter(Mandatory)][System.Diagnostics.Stopwatch] $Clock,
        [Parameter(Mandatory)][int] $BudgetSeconds,
        [Parameter(Mandatory)][string] $Message
    )
    if ([int][Math]::Ceiling($Clock.Elapsed.TotalSeconds) -gt $BudgetSeconds) { throw $Message }
}

function Get-BootPhaseRemainingSeconds {
    param(
        [Parameter(Mandatory)][System.Diagnostics.Stopwatch] $Clock,
        [Parameter(Mandatory)][int] $BudgetSeconds
    )
    return $BudgetSeconds - [int][Math]::Ceiling($Clock.Elapsed.TotalSeconds)
}

# Second bootstatus client after the first one timed out and was confirmed terminated.
# $Boot carries the shared identity, budget and clock of Invoke-CiSimulatorBootStatus.
function Invoke-BootstatusRetry {
    param([Parameter(Mandatory)] $Boot)
    Assert-OwnedSimulatorRecord $Boot.StatePath $Boot.RunToken $Boot.SimulatorId $Boot.SimulatorName $Boot.RuntimeIdentifier
    $remaining = Get-BootPhaseRemainingSeconds $Boot.Clock $Boot.InternalBudgetSeconds
    $preRetryReserve = (3 * $Boot.ProcessCleanupReserve) + $Boot.MinimumRetrySeconds + $Boot.MinimumInventoryTimeout
    $preRetryTimeout = [Math]::Min($Boot.InventoryTimeoutSeconds, $remaining - $preRetryReserve)
    if ($preRetryTimeout -lt 1) { throw 'Insufficient internal boot phase budget remains for a safe ownership check and retry.' }
    $entry = Get-VerifiedSimulatorInventoryEntry $Boot.XcrunPath $Boot.SimulatorId $preRetryTimeout 'simctl inventory before retry' $Boot.ExecutablePrefixArguments $Boot.RuntimeIdentifier $Boot.SimulatorName
    Assert-BootPhaseWithinBudget $Boot.Clock $Boot.InternalBudgetSeconds 'Simulator boot phase deadline was exceeded while checking ownership before retry.'
    if (-not $entry -or $entry.RuntimeIdentifier -ne $Boot.RuntimeIdentifier -or $entry.Device.name -ne $Boot.SimulatorName -or
        $entry.Device.state -notin @('Created', 'Shutdown', 'Booting', 'Booted')) {
        throw 'The exact run-owned simulator is absent or has unexpected identity/state; refusing boot retry.'
    }
    Assert-OwnedSimulatorRecord $Boot.StatePath $Boot.RunToken $Boot.SimulatorId $Boot.SimulatorName $Boot.RuntimeIdentifier
    $remaining = Get-BootPhaseRemainingSeconds $Boot.Clock $Boot.InternalBudgetSeconds
    $retryLimit = [Math]::Min($Boot.RetryMaximumSeconds, $remaining - ($Boot.InventoryMinimumWorstCase + (2 * $Boot.ProcessCleanupReserve)))
    if ($retryLimit -lt $Boot.MinimumRetrySeconds) { throw 'Insufficient internal boot phase budget remains for a second bootstatus client.' }
    Write-Information "SIMULATOR BOOTSTATUS RETRY utc=$([DateTime]::UtcNow.ToString('o')) udid=$($Boot.SimulatorId) timeout_seconds=$retryLimit" -InformationAction Continue
    $second = Invoke-ManagedProcess $Boot.XcrunPath $Boot.BootArguments $retryLimit 'simctl bootstatus attempt=2'
    Assert-BootPhaseWithinBudget $Boot.Clock $Boot.InternalBudgetSeconds 'Simulator boot phase deadline was exceeded after retry bootstatus client.'
    if (-not $second.TerminationConfirmed -or -not $second.OutputDrained) { throw 'The retry bootstatus client did not terminate and drain its output safely.' }
    if ($second.TimedOut) { throw 'The fresh bootstatus client timed out; no further retry is permitted.' }
    if ($second.ExitCode -ne 0) { throw "simctl bootstatus failed on retry with exit code $($second.ExitCode)." }
}

function Invoke-CiSimulatorBootStatus {
    param(
        [Parameter(Mandatory)][string] $XcrunPath,
        [Parameter(Mandatory)][string] $RunToken,
        [Parameter(Mandatory)][string] $StatePath,
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][string] $SimulatorName,
        [Parameter(Mandatory)][string] $RuntimeIdentifier,
        [int] $FirstAttemptSeconds = 180,
        [int] $RetryMaximumSeconds = 60,
        [int] $InternalBudgetSeconds = 270,
        [int] $InventoryTimeoutSeconds = 60,
        [string[]] $ExecutablePrefixArguments = @(),
        [int] $MinimumRetrySeconds = 10,
        [int] $MinimumFirstAttemptSeconds = 30
    )
    $phaseClock = [System.Diagnostics.Stopwatch]::StartNew()
    # Each timed-out client may use up to 5s to confirm process-tree termination
    # and 3s to drain redirected streams. Reserve that cleanup time per client.
    $processCleanupReserve = 8
    $minimumInventoryTimeout = 1
    $inventoryMinimumWorstCase = $minimumInventoryTimeout + $processCleanupReserve
    $firstReserve = (2 * $inventoryMinimumWorstCase) + $MinimumRetrySeconds + (2 * $processCleanupReserve)
    $firstLimit = [Math]::Min($FirstAttemptSeconds, $InternalBudgetSeconds - $firstReserve)
    Write-Information "SIMULATOR BOOT BUDGET available_seconds=$InternalBudgetSeconds first_timeout_seconds=$firstLimit" -InformationAction Continue
    if ($firstLimit -lt $MinimumFirstAttemptSeconds) { throw 'Insufficient simulator boot phase budget remains to start bootstatus safely.' }
    $bootArguments = @($ExecutablePrefixArguments) + @('simctl', 'bootstatus', $SimulatorId, '-b')
    $boot = [pscustomobject]@{
        XcrunPath = $XcrunPath
        RunToken = $RunToken
        StatePath = $StatePath
        SimulatorId = $SimulatorId
        SimulatorName = $SimulatorName
        RuntimeIdentifier = $RuntimeIdentifier
        ExecutablePrefixArguments = $ExecutablePrefixArguments
        BootArguments = $bootArguments
        Clock = $phaseClock
        InternalBudgetSeconds = $InternalBudgetSeconds
        InventoryTimeoutSeconds = $InventoryTimeoutSeconds
        RetryMaximumSeconds = $RetryMaximumSeconds
        MinimumRetrySeconds = $MinimumRetrySeconds
        MinimumInventoryTimeout = $minimumInventoryTimeout
        ProcessCleanupReserve = $processCleanupReserve
        InventoryMinimumWorstCase = $inventoryMinimumWorstCase
    }
    $first = Invoke-ManagedProcess $XcrunPath $bootArguments $firstLimit 'simctl bootstatus attempt=1'
    Assert-BootPhaseWithinBudget $phaseClock $InternalBudgetSeconds 'Simulator boot phase deadline was exceeded after first bootstatus client.'
    if (-not $first.TerminationConfirmed -or -not $first.OutputDrained) { throw 'The bootstatus client did not terminate and drain its output safely; refusing retry/readiness.' }
    if (-not $first.TimedOut) {
        if ($first.ExitCode -ne 0) { throw "simctl bootstatus failed on first attempt with exit code $($first.ExitCode)." }
    }
    else {
        Invoke-BootstatusRetry $boot
    }
    # The exact Booted inventory check runs in the SimulatorReady phase after the app build. Right after
    # the first boot of a new simulator CoreSimulator answered `simctl list` only after up to 90 s; three
    # minutes later in under 1 s (measured on macos-15).
    Write-Information "SIMULATOR BOOTSTATUS COMPLETED utc=$([DateTime]::UtcNow.ToString('o')) udid=$SimulatorId" -InformationAction Continue
}

function Get-RuntimeMetadataVersion {
    param([Parameter(Mandatory)] $Metadata)
    $versionText = [string]$Metadata.version
    $versionSource = 'simctl-runtime-metadata.version'
    if ([string]::IsNullOrWhiteSpace($versionText)) {
        $runtimeNameMatch = [regex]::Match([string]$Metadata.name, '^iOS\s+(\d+\.\d+(?:\.\d+)?)$')
        if ($runtimeNameMatch.Success) {
            $versionText = $runtimeNameMatch.Groups[1].Value
            $versionSource = 'simctl-runtime-metadata.name'
        }
    }
    if ([string]::IsNullOrWhiteSpace($versionText)) {
        $versionText = [string]$Metadata.SimulatorVersion
        if (-not [string]::IsNullOrWhiteSpace($versionText)) { $versionSource = 'simctl-runtime-metadata.SimulatorVersion' }
    }
    return [pscustomobject]@{ Text = $versionText; Source = $versionSource }
}

# Returns the runtime version and its source, or $null when the runtime is not an eligible iOS 17+ runtime.
function Resolve-EligibleRuntimeVersion {
    param(
        [Parameter(Mandatory)][string] $RuntimeIdentifier,
        $Metadata
    )
    $identifierMatch = [regex]::Match($RuntimeIdentifier, '^com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+)-(\d+)(?:-(\d+))?$')
    if (-not $identifierMatch.Success) { return $null }
    $identifierHasPatch = $identifierMatch.Groups[3].Success
    $identifierPatch = if ($identifierHasPatch) { [int]$identifierMatch.Groups[3].Value } else { 0 }
    $identifierMajor = [int]$identifierMatch.Groups[1].Value
    $identifierMinor = [int]$identifierMatch.Groups[2].Value
    if (-not $Metadata -or $Metadata.isAvailable -ne $true) { return $null }
    $versionInfo = Get-RuntimeMetadataVersion $Metadata
    if ([string]::IsNullOrWhiteSpace($versionInfo.Text)) { return $null }
    $versionMatch = [regex]::Match($versionInfo.Text, '^(\d+)\.(\d+)(?:\.(\d+))?$')
    if (-not $versionMatch.Success) { return $null }
    $metadataPatch = if ($versionMatch.Groups[3].Success) { [int]$versionMatch.Groups[3].Value } else { 0 }
    $runtimeVersion = [version]::new([int]$versionMatch.Groups[1].Value, [int]$versionMatch.Groups[2].Value, $metadataPatch)
    if ($runtimeVersion.Major -ne $identifierMajor -or $runtimeVersion.Minor -ne $identifierMinor) { return $null }
    if ($identifierHasPatch -and $identifierPatch -ne $runtimeVersion.Build) { return $null }
    if ($runtimeVersion -lt [version]'17.0') { return $null }
    return [pscustomobject]@{ Version = $runtimeVersion; Source = $versionInfo.Source }
}

function Get-EligibleIphoneSimulatorCandidates {
    param(
        [Parameter(Mandatory)] $DeviceInventory,
        [Parameter(Mandatory)][object[]] $RuntimeMetadata
    )
    $runtimeByIdentifier = @{}
    foreach ($runtime in $RuntimeMetadata) {
        if (-not [string]::IsNullOrWhiteSpace([string]$runtime.identifier)) {
            $runtimeByIdentifier[[string]$runtime.identifier] = $runtime
        }
    }
    $candidates = @(
        foreach ($runtimeGroup in $DeviceInventory.devices.PSObject.Properties) {
            $resolved = Resolve-EligibleRuntimeVersion ([string]$runtimeGroup.Name) $runtimeByIdentifier[[string]$runtimeGroup.Name]
            if (-not $resolved) { continue }
            foreach ($device in $runtimeGroup.Value) {
                if ($device.isAvailable -ne $true -or [string]$device.name -notlike 'iPhone*') { continue }
                [pscustomobject]@{
                    RuntimeVersion = $resolved.Version
                    RuntimeVersionSource = $resolved.Source
                    RuntimeIdentifier = [string]$runtimeGroup.Name
                    RuntimeMajor = $resolved.Version.Major
                    Device = $device
                }
            }
        }
    )
    @($candidates | Sort-Object `
        @{ Expression = 'RuntimeVersion'; Descending = $true }, `
        @{ Expression = 'RuntimeIdentifier'; Descending = $false }, `
        @{ Expression = { [string]$_.Device.name }; Descending = $false }, `
        @{ Expression = { [string]$_.Device.udid }; Descending = $false })
}

function Assert-PinnedFlutter {
    Write-Information "SDK CHECK START utc=$([DateTime]::UtcNow.ToString('o'))" -InformationAction Continue
    if (-not (Test-Path -LiteralPath $flutterCommand -PathType Leaf)) {
        throw "Pinned Flutter SDK not found at '$flutterCommand'. Set -FlutterSdkRoot or GAINER_FLUTTER_SDK_ROOT."
    }
    $versionJson = & $flutterCommand --version --machine | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) {
        throw 'Flutter could not report its SDK version.'
    }
    if ($versionJson.channel -ne $toolchain.flutter.channel -or
        $versionJson.frameworkVersion -ne $expectedFlutterVersion -or
        $versionJson.frameworkRevision -ne $toolchain.flutter.revision -or
        $versionJson.dartSdkVersion -ne $toolchain.flutter.dartVersion) {
        throw "Flutter SDK mismatch. Required stable Flutter $expectedFlutterVersion (revision $($toolchain.flutter.revision), Dart $($toolchain.flutter.dartVersion)); found channel '$($versionJson.channel)', Flutter '$($versionJson.frameworkVersion)', revision '$($versionJson.frameworkRevision)', Dart '$($versionJson.dartSdkVersion)'."
    }
    if ([System.Runtime.InteropServices.RuntimeInformation]::IsOSPlatform([System.Runtime.InteropServices.OSPlatform]::OSX) -and
        $toolchain.flutter.macos.archive -match 'macos_arm64') {
        $actualArch = & /usr/bin/uname -m
        if ($LASTEXITCODE -ne 0 -or $actualArch.Trim() -ne 'arm64') {
            throw "Pinned Flutter archive requires native arm64; found '$actualArch'."
        }
    }
    Write-Information "SDK CHECK END utc=$([DateTime]::UtcNow.ToString('o')) version=$($versionJson.frameworkVersion) revision=$($versionJson.frameworkRevision) dart=$($versionJson.dartSdkVersion)" -InformationAction Continue
}

function Invoke-ToolchainPhase {
    Assert-PinnedFlutter
    New-Item -ItemType Directory -Force -Path $runStateRoot | Out-Null
    $doctorReportRoot = Join-Path $repositoryRoot 'artifacts/mobile/toolchain'
    New-Item -ItemType Directory -Force -Path $doctorReportRoot | Out-Null
    $doctorPath = Join-Path $doctorReportRoot 'flutter-doctor.txt'
    Write-Information "COMMAND START phase=Toolchain utc=$([DateTime]::UtcNow.ToString('o')) command=flutter doctor --verbose" -InformationAction Continue
    $doctorTimer = [System.Diagnostics.Stopwatch]::StartNew()
    $doctorOutput = & $flutterCommand doctor --verbose 2>&1
    $doctorExitCode = $LASTEXITCODE
    $doctorTimer.Stop()
    $doctorText = $doctorOutput | Out-String
    $doctorOutput | Tee-Object -FilePath $doctorPath
    $xcodeConfirmed = $doctorText -match '\[✓\] Xcode - develop for iOS and macOS'
    $xcodeMatchesPin = $false
    $xcodeVersionText = ''
    if ([System.Runtime.InteropServices.RuntimeInformation]::IsOSPlatform([System.Runtime.InteropServices.OSPlatform]::OSX)) {
        $xcodeVersion = & /usr/bin/xcodebuild -version 2>&1
        $xcodeExitCode = $LASTEXITCODE
        $xcodeVersionText = $xcodeVersion | Out-String
        $xcodeMatchesPin = $xcodeExitCode -eq 0 -and $xcodeVersionText -match "(?m)^Xcode $([regex]::Escape([string]$toolchain.xcode.version))\s*$"
    }
    $doctorState = [ordered]@{
        runToken = $runToken
        recordedAtUtc = [DateTime]::UtcNow.ToString('o')
        doctorExitCode = $doctorExitCode
        xcodeConfirmed = [bool]$xcodeConfirmed
        xcodeMatchesPin = [bool]$xcodeMatchesPin
        xcodeVersion = $xcodeVersionText.Trim()
        doctorReport = $doctorPath
    }
    $doctorState | ConvertTo-Json | Set-Content -LiteralPath $doctorStatePath -Encoding utf8
    Write-Information "COMMAND END phase=Toolchain utc=$([DateTime]::UtcNow.ToString('o')) elapsed_seconds=$([Math]::Round($doctorTimer.Elapsed.TotalSeconds, 2)) exit_code=$doctorExitCode xcode_confirmed=$xcodeConfirmed xcode_matches_pin=$xcodeMatchesPin" -InformationAction Continue
    if ($doctorExitCode -ne 0) {
        Write-Warning "flutter doctor exited $doctorExitCode. Full report saved at '$doctorPath'; Android or optional host warnings do not replace the explicit Xcode check."
    }
}

function Invoke-FlutterChecksPhase {
    Assert-PinnedFlutter
    Push-Location $mobileRoot
    try {
        Invoke-Checked $flutterCommand @('pub', 'get', '--enforce-lockfile')
        $extraFormatPaths = @(@('integration_test', 'test_driver') | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
        Invoke-Checked $dartCommand (@('format', '--output=none', '--set-exit-if-changed', 'lib', 'test', 'pigeons') + $extraFormatPaths)
        $codegenRoot = Join-Path $repositoryRoot 'artifacts/mobile-codegen-check'
        New-Item -ItemType Directory -Force -Path $codegenRoot | Out-Null
        # Jede Pigeon-Definition hat eigene Ausgaben; alle werden gegen den Stand im Repo geprüft.
        $pigeonSchemas = @(
            @{ Schema = 'pigeons/mobile_platform_api.dart'; Dart = 'lib/data/services/platform/generated/mobile_platform_api.dart'; Swift = 'ios/Runner/MobilePlatformApi.g.swift' },
            @{ Schema = 'pigeons/health_activity_api.dart'; Dart = 'lib/data/services/platform/generated/health_activity_api.dart'; Swift = 'ios/Runner/HealthActivityApi.g.swift' }
        )
        foreach ($pigeon in $pigeonSchemas) {
            $candidateDart = Join-Path $codegenRoot (Split-Path -Leaf $pigeon.Dart)
            $candidateSwift = Join-Path $codegenRoot (Split-Path -Leaf $pigeon.Swift)
            $candidateInput = Join-Path $codegenRoot ('pigeon_input_' + (Split-Path -Leaf $pigeon.Schema))
            $schema = Get-Content -LiteralPath $pigeon.Schema -Raw
            $dartOut = "dartOut: '$($pigeon.Dart)'"
            $swiftOut = "swiftOut: '$($pigeon.Swift)'"
            if (-not $schema.Contains($dartOut) -or -not $schema.Contains($swiftOut)) {
                throw "Pigeon schema '$($pigeon.Schema)' must declare $dartOut and $swiftOut on single lines."
            }
            $schema = $schema.Replace($dartOut, "dartOut: '$($candidateDart.Replace('\', '/'))'")
            $schema = $schema.Replace($swiftOut, "swiftOut: '$($candidateSwift.Replace('\', '/'))'")
            Set-Content -LiteralPath $candidateInput -Value $schema -NoNewline -Encoding utf8
            Invoke-Checked $dartCommand @('run', 'pigeon', '--input', $candidateInput)
            Invoke-Checked $dartCommand @('format', $candidateDart)
            $committedDart = Join-Path $mobileRoot $pigeon.Dart
            $committedSwift = Join-Path $mobileRoot $pigeon.Swift
            foreach ($pair in @(
                    @{ Expected = $committedDart; Actual = $candidateDart },
                    @{ Expected = $committedSwift; Actual = $candidateSwift }
                )) {
                if (-not (Test-Path -LiteralPath $pair.Expected -PathType Leaf)) {
                    throw "Generated Pigeon binding is missing: '$($pair.Expected)'."
                }
                $expectedHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $pair.Expected).Hash
                $actualHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $pair.Actual).Hash
                if ($expectedHash -ne $actualHash) {
                    throw "Pigeon bindings are stale: '$($pair.Expected)'. Regenerate with the pinned toolchain and include the result."
                }
            }
        }
        Invoke-Checked $dartCommand (@('format', '--output=none', '--set-exit-if-changed', 'lib', 'test', 'pigeons') + $extraFormatPaths)
        Invoke-Checked $flutterCommand @('analyze', '--fatal-infos')
    }
    finally {
        Pop-Location
    }
    Invoke-DartComplexityCheck
}

# Sonar S3776 (cognitive complexity at most 15) for all of apps/mobile/lib with the pinned
# tool package tools/dart-complexity; Sonar stays the binding gate. lints.dart in the same
# package checks the app conventions flutter analyze does not know (layer imports, Cupertino
# only, clipboard and haptics, synced-table writes, Sonar S3358 and S107, unreachable files).
function Invoke-DartComplexityCheck {
    $python = Get-Command 'python3', 'python' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $python) {
        throw 'Python 3 is required for scripts/check_dart_cognitive_complexity.py.'
    }
    $originalPath = $env:PATH
    Push-Location (Join-Path $repositoryRoot 'tools/dart-complexity')
    try {
        # The check script calls `dart` from PATH; use the pinned SDK, not a global one.
        $env:PATH = (Split-Path -Parent $dartCommand) + [System.IO.Path]::PathSeparator + $originalPath
        Invoke-Checked $dartCommand @('pub', 'get', '--enforce-lockfile')
        Invoke-Checked $dartCommand @('test')
        Invoke-Checked $python.Source @((Join-Path $repositoryRoot 'scripts/check_dart_cognitive_complexity.py'), '--all')
        Invoke-Checked $dartCommand @('lints.dart', $mobileRoot)
    }
    finally {
        $env:PATH = $originalPath
        Pop-Location
    }
}

function Invoke-FlutterTestsPhase {
    Assert-PinnedFlutter
    Push-Location $mobileRoot
    try {
        Invoke-Checked $flutterCommand @('pub', 'get', '--enforce-lockfile')
        # Goldens are Linux references; rasterization differs on macOS, so the
        # Linux jobs run them instead.
        Invoke-Checked $flutterCommand @('test', '--exclude-tags', 'golden')
    }
    finally {
        Pop-Location
    }
}

function Assert-IosBuildPrerequisites {
    if (-not (Test-Path -LiteralPath $doctorStatePath -PathType Leaf)) {
        throw "Missing fresh Toolchain phase record '$doctorStatePath'; run the Toolchain phase first."
    }
    $doctorState = Get-Content -LiteralPath $doctorStatePath -Raw | ConvertFrom-Json
    if ($doctorState.runToken -ne $runToken -or -not $doctorState.xcodeConfirmed -or -not $doctorState.xcodeMatchesPin) {
        throw "The preceding Toolchain phase did not confirm pinned Xcode for this workflow run (expected token '$runToken')."
    }
    Assert-PinnedXcode
}

# The simulator boot needs only the pinned Xcode, not Flutter or the doctor record, so CI can
# start it before the Flutter SDK is installed.
function Assert-PinnedXcode {
    if (-not [System.Runtime.InteropServices.RuntimeInformation]::IsOSPlatform(
            [System.Runtime.InteropServices.OSPlatform]::OSX)) {
        throw 'An iOS Simulator build requires macOS and Xcode; this host is not macOS.'
    }
    $xcodePath = "/Applications/Xcode_$($toolchain.xcode.version).app/Contents/Developer"
    if (-not (Test-Path -LiteralPath $xcodePath -PathType Container)) {
        $available = & /usr/bin/xcode-select -p 2>$null
        throw "Pinned Xcode $($toolchain.xcode.version) is required at '$xcodePath'; selected Xcode is '$available'."
    }
    Invoke-Checked '/usr/bin/sudo' @('/usr/bin/xcode-select', '--switch', $xcodePath)
    $xcodeVersion = & /usr/bin/xcodebuild -version
    if ($LASTEXITCODE -ne 0 -or $xcodeVersion -notcontains "Xcode $($toolchain.xcode.version)") {
        throw "Expected Xcode $($toolchain.xcode.version), found '$($xcodeVersion -join ' ')'."
    }
    Write-Information ($xcodeVersion -join "`n") -InformationAction Continue
}

function Assert-EmbeddedWatchApp {
    $runnerInfoPlist = Join-Path $simulatorAppPath 'Info.plist'
    $watchInfoPlist = Join-Path $simulatorAppPath 'Watch/GainerWatch.app/Info.plist'
    if (-not (Test-Path -LiteralPath $watchInfoPlist -PathType Leaf)) {
        throw "Embedded watch app Info.plist is missing: '$watchInfoPlist'."
    }
    Invoke-Checked '/usr/bin/plutil' @('-lint', $watchInfoPlist)
    $isWatchApp = (& /usr/libexec/PlistBuddy -c 'Print :WKApplication' $watchInfoPlist | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $isWatchApp -ne 'true') {
        throw "Embedded watch app is not a watchOS app (WKApplication '$isWatchApp')."
    }
    $runnerBundleId = (& /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' $runnerInfoPlist | Out-String).Trim()
    $companionId = (& /usr/libexec/PlistBuddy -c 'Print :WKCompanionAppBundleIdentifier' $watchInfoPlist | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $companionId -ne $runnerBundleId) {
        throw "Embedded watch app names companion '$companionId' instead of '$runnerBundleId'."
    }
    $watchBundleId = (& /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' $watchInfoPlist | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $watchBundleId -ne "$runnerBundleId.watchkitapp") {
        throw "Embedded watch app has bundle identifier '$watchBundleId'; expected '$runnerBundleId.watchkitapp'."
    }
}

function Invoke-IosBuildPhase {
    Assert-PinnedFlutter
    Assert-IosBuildPrerequisites
    Push-Location $mobileRoot
    try {
        # Flutter only writes Generated.xcconfig and the plugin Swift package here; the Xcode
        # build below runs Flutter's build script itself. A config-only run needs no simulator
        # ID even with the watch companion app.
        Invoke-Checked $flutterCommand @('build', 'ios', '--simulator', '--debug', '--config-only')
        # One build for app, widget and watch extensions and the test bundle; NativeTests runs
        # them with test-without-building. The generic destination does not wait for a
        # simulator, so the build can run while CI still boots one; arm64 is the runner's and
        # the simulator's architecture.
        Invoke-Checked '/usr/bin/xcodebuild' @(
            '-workspace', 'ios/Runner.xcworkspace',
            '-scheme', 'Runner',
            '-destination', 'generic/platform=iOS Simulator',
            '-derivedDataPath', $iosDerivedDataPath,
            '-quiet',
            'ARCHS=arm64',
            'CODE_SIGNING_ALLOWED=NO',
            'CODE_SIGNING_REQUIRED=NO',
            'build-for-testing'
        )
        Assert-EmbeddedWatchApp
        $widgetInfoPlist = Join-Path $simulatorAppPath 'PlugIns/WidgetExtension.appex/Info.plist'
        if (-not (Test-Path -LiteralPath $widgetInfoPlist -PathType Leaf)) {
            throw "Built Widget extension Info.plist is missing: '$widgetInfoPlist'."
        }
        Invoke-Checked '/usr/bin/plutil' @('-lint', $widgetInfoPlist)
        $extensionPoint = & /usr/libexec/PlistBuddy -c 'Print :NSExtension:NSExtensionPointIdentifier' $widgetInfoPlist
        if ($LASTEXITCODE -ne 0 -or $extensionPoint -ne 'com.apple.widgetkit-extension') {
            throw "Built Widget extension has an invalid NSExtensionPointIdentifier: '$extensionPoint'."
        }
    }
    finally {
        Pop-Location
    }
}

function Get-SelectedIphoneSimulator {
    $simulatorOutput = & /usr/bin/xcrun simctl list devices available --json
    if ($LASTEXITCODE -ne 0) { throw 'Could not enumerate available iOS simulators.' }
    $simulatorInventory = $simulatorOutput | ConvertFrom-Json
    $runtimeOutput = & /usr/bin/xcrun simctl list runtimes --json
    if ($LASTEXITCODE -ne 0) { throw 'Could not enumerate iOS Simulator runtime metadata from the pinned Xcode.' }
    $runtimeInventory = $runtimeOutput | ConvertFrom-Json
    if (-not $runtimeInventory.runtimes) { throw 'Pinned Xcode returned no Simulator runtime metadata.' }
    $availableIPhones = @(Get-EligibleIphoneSimulatorCandidates $simulatorInventory ([object[]]$runtimeInventory.runtimes))
    if ($availableIPhones.Count -eq 0) {
        throw 'No available iPhone simulator for iOS 17+ matched the pinned Xcode runtime metadata.'
    }
    return $availableIPhones[0]
}

function Resolve-SimulatorDeviceTypeIdentifier {
    param([Parameter(Mandatory)] $Device)
    $deviceTypeIdentifier = [string]$Device.deviceTypeIdentifier
    if (-not [string]::IsNullOrWhiteSpace($deviceTypeIdentifier)) { return $deviceTypeIdentifier }
    $deviceTypesOutput = & /usr/bin/xcrun simctl list devicetypes --json
    if ($LASTEXITCODE -ne 0) { throw 'Could not enumerate simulator device types.' }
    $deviceTypesInventory = $deviceTypesOutput | ConvertFrom-Json
    $matchingTypes = @(
        $deviceTypesInventory.devicetypes |
            Where-Object { $_.name -eq $Device.name -and ($_.productFamily -eq 'iPhone' -or $_.name -like 'iPhone*') }
    )
    if ($matchingTypes.Count -ne 1 -or [string]::IsNullOrWhiteSpace([string]$matchingTypes[0].identifier)) {
        throw "Could not resolve one iPhone simulator device type for '$($Device.name)' from simctl JSON."
    }
    return [string]$matchingTypes[0].identifier
}

function New-OwnedCiSimulatorTarget {
    param([Parameter(Mandatory)] $Selected)
    $device = $Selected.Device
    $deviceTypeIdentifier = Resolve-SimulatorDeviceTypeIdentifier $device
    $simulatorName = "Gainer-CI-$runToken"
    Write-Information "SIMULATOR CREATE START utc=$([DateTime]::UtcNow.ToString('o')) name=$simulatorName runtime=$($Selected.RuntimeIdentifier) deviceType=$deviceTypeIdentifier sourceDevice=$($device.name)" -InformationAction Continue
    $createOutput = & /usr/bin/xcrun simctl create $simulatorName $deviceTypeIdentifier $Selected.RuntimeIdentifier
    $createExitCode = $LASTEXITCODE
    $simulatorId = [string]($createOutput | Select-Object -Last 1)
    $simulatorId = $simulatorId.Trim()
    if ($createExitCode -ne 0 -or $simulatorId -notmatch '^[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$') {
        throw "Could not create an isolated CI simulator; simctl returned '$simulatorId' (exit $createExitCode)."
    }
    return [pscustomobject]@{
        SimulatorId = $simulatorId
        SimulatorName = $simulatorName
        InitialState = 'Created'
        Owned = $true
        DeviceTypeIdentifier = $deviceTypeIdentifier
    }
}

function Get-LocalSimulatorTarget {
    param([Parameter(Mandatory)] $Device)
    $initialState = [string]$Device.state
    if ($initialState -notin @('Shutdown', 'Booted', 'Booting')) {
        throw "Selected iPhone simulator is in an unexpected state '$initialState'."
    }
    return [pscustomobject]@{
        SimulatorId = [string]$Device.udid
        SimulatorName = [string]$Device.name
        InitialState = $initialState
        Owned = $false
        DeviceTypeIdentifier = [string]$Device.deviceTypeIdentifier
    }
}

function Get-LocalSimulatorDeviceAfterBoot {
    param([Parameter(Mandatory)][string] $SimulatorId)
    $deviceOutput = & /usr/bin/xcrun simctl list devices available --json
    if ($LASTEXITCODE -ne 0) { throw 'Could not re-check simulator state after boot.' }
    $devicesAfterBoot = ($deviceOutput | ConvertFrom-Json).devices
    foreach ($runtime in $devicesAfterBoot.PSObject.Properties) {
        foreach ($candidateDevice in $runtime.Value) {
            if ($candidateDevice.udid -eq $SimulatorId) { return $candidateDevice }
        }
    }
    return $null
}

function Invoke-SimulatorBootPhase {
    Assert-PinnedXcode
    $selected = Get-SelectedIphoneSimulator
    $isGitHubActions = $env:GITHUB_ACTIONS -eq 'true'
    $target = if ($isGitHubActions) { New-OwnedCiSimulatorTarget $selected } else { Get-LocalSimulatorTarget $selected.Device }
    $simulatorId = $target.SimulatorId
    $simulatorName = $target.SimulatorName
    $initialState = $target.InitialState
    $simulatorOwned = $target.Owned

    $simulatorState = [ordered]@{
        runToken = $runToken
        recordedAtUtc = [DateTime]::UtcNow.ToString('o')
        simulatorId = $simulatorId
        simulatorName = $simulatorName
        runtimeIdentifier = $selected.RuntimeIdentifier
        runtimeMajor = $selected.RuntimeMajor
        deviceTypeIdentifier = $target.DeviceTypeIdentifier
        owned = $simulatorOwned
        state = $initialState
    }
    New-Item -ItemType Directory -Force -Path $runStateRoot | Out-Null
    $simulatorState | ConvertTo-Json | Set-Content -LiteralPath $simulatorStatePath -Encoding utf8
    Write-Information "SIMULATOR SELECTED utc=$([DateTime]::UtcNow.ToString('o')) name=$simulatorName ios_version=$($selected.RuntimeVersion) version_source=$($selected.RuntimeVersionSource) xcode=$($toolchain.xcode.version) runtime=$($selected.RuntimeIdentifier) udid=$simulatorId owned=$simulatorOwned initialState=$initialState" -InformationAction Continue
    if ($isGitHubActions) {
        Write-Information "SIMULATOR DYLD CACHE PREPARE START utc=$([DateTime]::UtcNow.ToString('o')) runtime=$($selected.RuntimeIdentifier)" -InformationAction Continue
        Invoke-Checked '/usr/bin/xcrun' @('simctl', 'runtime', 'dyld_shared_cache', 'update', $selected.RuntimeIdentifier)
        Write-Information "SIMULATOR DYLD CACHE PREPARE END utc=$([DateTime]::UtcNow.ToString('o')) runtime=$($selected.RuntimeIdentifier)" -InformationAction Continue
    }
    Write-Information "SIMULATOR BOOTSTATUS START utc=$([DateTime]::UtcNow.ToString('o')) udid=$simulatorId" -InformationAction Continue
    if ($isGitHubActions) {
        $availableBootBudget = 270 - [int][Math]::Ceiling($script:PhaseTimer.Elapsed.TotalSeconds)
        Invoke-CiSimulatorBootStatus '/usr/bin/xcrun' $runToken $simulatorStatePath $simulatorId $simulatorName $selected.RuntimeIdentifier -InternalBudgetSeconds $availableBootBudget
        # SimulatorReady confirms the Booted state from the inventory once CoreSimulator has settled.
        $simulatorState.state = 'BootstatusCompleted'
    }
    else {
        Invoke-Checked '/usr/bin/xcrun' @('simctl', 'bootstatus', $simulatorId, '-b')
        $deviceAfterBoot = Get-LocalSimulatorDeviceAfterBoot $simulatorId
        if (-not $deviceAfterBoot -or $deviceAfterBoot.state -ne 'Booted') {
            throw "Simulator $simulatorId did not reach Booted state after bootstatus."
        }
        $simulatorState.state = $deviceAfterBoot.state
    }
    $simulatorState.recordedAtUtc = [DateTime]::UtcNow.ToString('o')
    $simulatorState | ConvertTo-Json | Set-Content -LiteralPath $simulatorStatePath -Encoding utf8
    Write-Information "SIMULATOR BOOTED utc=$([DateTime]::UtcNow.ToString('o')) name=$simulatorName runtimeMajor=$($selected.RuntimeMajor) runtime=$($selected.RuntimeIdentifier) udid=$simulatorId owned=$simulatorOwned state=$($simulatorState.state)" -InformationAction Continue
}

function Invoke-SimulatorReadyPhase {
    Assert-PinnedXcode
    if (-not (Test-Path -LiteralPath $simulatorStatePath -PathType Leaf)) {
        throw "Missing simulator boot record '$simulatorStatePath'; run SimulatorBoot first."
    }
    $simulatorState = Get-Content -LiteralPath $simulatorStatePath -Raw | ConvertFrom-Json
    if ($simulatorState.runToken -ne $runToken) {
        throw "Simulator boot record is stale for this workflow run (expected token '$runToken')."
    }
    if ($simulatorState.state -eq 'Booted') {
        Write-Information "SIMULATOR READY utc=$([DateTime]::UtcNow.ToString('o')) udid=$($simulatorState.simulatorId) source=boot-phase" -InformationAction Continue
        return
    }
    if ($simulatorState.state -ne 'BootstatusCompleted') {
        throw "Simulator boot did not complete (state '$($simulatorState.state)')."
    }
    Assert-OwnedSimulatorRecord $simulatorStatePath $runToken ([string]$simulatorState.simulatorId) ([string]$simulatorState.simulatorName) ([string]$simulatorState.runtimeIdentifier)
    # One query, no second attempt: a hang here is a failure, not something to retry. A rerun of
    # only the XCTest job reaches this shortly after the first boot, when `simctl list` answered
    # only after up to 90 s.
    $ready = Get-VerifiedSimulatorInventoryEntry '/usr/bin/xcrun' ([string]$simulatorState.simulatorId) 150 'simctl readiness inventory' @() ([string]$simulatorState.runtimeIdentifier) ([string]$simulatorState.simulatorName) -RequireBooted
    if (-not $ready) {
        throw "Simulator $($simulatorState.simulatorId) is missing from the simulator inventory."
    }
    $simulatorState.state = 'Booted'
    $simulatorState.recordedAtUtc = [DateTime]::UtcNow.ToString('o')
    $simulatorState | ConvertTo-Json | Set-Content -LiteralPath $simulatorStatePath -Encoding utf8
    Write-Information "SIMULATOR READY utc=$([DateTime]::UtcNow.ToString('o')) name=$($simulatorState.simulatorName) runtime=$($simulatorState.runtimeIdentifier) udid=$($simulatorState.simulatorId) state=Booted" -InformationAction Continue
}

# Needs only Xcode and the products of IosBuild, so CI runs it on a second runner that booted the
# simulator while the first one built.
function Invoke-NativeTestsPhase {
    Assert-PinnedXcode
    if (-not (Test-Path -LiteralPath $simulatorStatePath -PathType Leaf)) {
        throw "Missing simulator boot record '$simulatorStatePath'; run SimulatorBoot first."
    }
    $simulatorState = Get-Content -LiteralPath $simulatorStatePath -Raw | ConvertFrom-Json
    if ($simulatorState.runToken -ne $runToken -or $simulatorState.state -ne 'Booted') {
        throw "Simulator boot record is stale or incomplete for this workflow run (expected token '$runToken')."
    }
    if ($env:GITHUB_ACTIONS -eq 'true' -and $simulatorState.owned -ne $true) {
        throw 'The CI native test phase requires a simulator created and owned by this workflow run.'
    }
    $nativeTestRoot = Join-Path $repositoryRoot 'artifacts/mobile/native-tests'
    $resultBundlePath = Join-Path $nativeTestRoot 'RunnerTests.xcresult'
    if (Test-Path -LiteralPath $resultBundlePath) {
        Remove-Item -LiteralPath $resultBundlePath -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $nativeTestRoot | Out-Null
    # A local derived data folder can keep a test run of an older SDK; the newest belongs to this build.
    $testRun = Get-ChildItem -LiteralPath (Join-Path $iosDerivedDataPath 'Build/Products') -Filter '*.xctestrun' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if (-not $testRun) {
        throw "No built test bundle under '$iosDerivedDataPath'; run the IosBuild phase first."
    }
    Invoke-Checked '/usr/bin/xcodebuild' @(
        '-xctestrun', $testRun.FullName,
        '-destination', "platform=iOS Simulator,id=$($simulatorState.simulatorId)",
        '-parallel-testing-enabled', 'NO',
        '-resultBundlePath', $resultBundlePath,
        'test-without-building'
    )
}

function Stop-SimulatorRunnerApp {
    # Native XCTest uses Runner.app as its test host on this same simulator, and a
    # stalled capture attempt can leave the app running. A surviving process can
    # make `simctl launch` reuse an app started without the integration-test
    # entrypoint, so only this bundle on the exact owned simulator is terminated.
    param(
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][string] $BundleId
    )
    Write-Information "SIMULATOR APP TERMINATE START utc=$([DateTime]::UtcNow.ToString('o')) udid=$($SimulatorId) bundle=$BundleId" -InformationAction Continue
    $terminateResult = Invoke-ManagedProcess '/usr/bin/xcrun' @(
        'simctl', 'terminate', $SimulatorId, $BundleId
    ) 20 'terminate prior Runner test-host process' -OutputPreviewLimit 2000
    if ($terminateResult.TimedOut -or -not $terminateResult.TerminationConfirmed -or
        -not $terminateResult.OutputDrained) {
        throw 'Could not confirm bounded cleanup of the Runner test-host process.'
    }
    $terminationMessage = "$($terminateResult.Stdout)`n$($terminateResult.Stderr)"
    $knownNotRunningMessage =
        $terminationMessage -match '(?i)domain=NSPOSIXErrorDomain,\s*code=3' -and
        $terminationMessage -match '(?i)(?:no such process|found nothing to terminate)'
    if ($terminateResult.ExitCode -eq 0) {
        Write-Information 'SIMULATOR APP TERMINATE END result=terminated' -InformationAction Continue
    }
    elseif ($terminateResult.ExitCode -eq 3 -and $knownNotRunningMessage) {
        Write-Information 'SIMULATOR APP TERMINATE END result=not_running' -InformationAction Continue
    }
    else {
        throw "Could not safely confirm the prior Runner process was absent: $($terminateResult.Stderr) $($terminateResult.Stdout)"
    }
}

function Get-OwnedBootedSimulatorState {
    if (-not (Test-Path -LiteralPath $simulatorStatePath -PathType Leaf)) {
        throw "Missing simulator boot record '$simulatorStatePath'; run SimulatorBoot first."
    }
    $simulatorState = Get-Content -LiteralPath $simulatorStatePath -Raw | ConvertFrom-Json
    if ($simulatorState.runToken -ne $runToken -or $simulatorState.owned -ne $true -or $simulatorState.state -ne 'Booted') {
        throw 'UI capture requires the Booted simulator owned by this workflow run.'
    }
    Assert-OwnedSimulatorRecord -StatePath $simulatorStatePath -RunToken $runToken `
        -SimulatorId $simulatorState.simulatorId -SimulatorName $simulatorState.simulatorName `
        -RuntimeIdentifier $simulatorState.runtimeIdentifier
    return $simulatorState
}

function Get-UiCaptureSimulatorInventory {
    param(
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][System.Diagnostics.Stopwatch] $PhaseClock,
        [Parameter(Mandatory)][int] $PhaseBudgetSeconds
    )
    $inventory = $null
    for ($attempt = 1; $attempt -le 2 -and $null -eq $inventory; $attempt++) {
        $remaining = [int][Math]::Floor($PhaseBudgetSeconds - $PhaseClock.Elapsed.TotalSeconds - 20)
        if ($remaining -lt 12) { throw 'UI capture ownership check exceeded its reserved phase budget.' }
        $result = Invoke-ManagedProcess '/usr/bin/xcrun' @('simctl', 'list', 'devices', $SimulatorId, '--json') `
            ([Math]::Min(25, $remaining)) "UI capture simulator inventory attempt $attempt" -SuppressOutputPreview
        if ($result.TimedOut) {
            if (-not $result.TerminationConfirmed -or -not $result.OutputDrained -or $attempt -eq 2) {
                throw 'Simulator inventory timed out without confirmed cleanup; refusing UI capture.'
            }
            continue
        }
        if (-not $result.TerminationConfirmed -or -not $result.OutputDrained -or $result.ExitCode -ne 0) {
            throw 'Simulator inventory failed; refusing UI capture.'
        }
        try { $inventory = $result.Stdout | ConvertFrom-Json }
        catch { throw 'Simulator inventory was invalid JSON; refusing UI capture.' }
    }
    return $inventory
}

function Test-OwnedSimulatorBooted {
    param(
        [Parameter(Mandatory)] $Inventory,
        [Parameter(Mandatory)] $SimulatorState
    )
    foreach ($runtime in $Inventory.devices.PSObject.Properties) {
        foreach ($device in $runtime.Value) {
            if ([string]$device.udid -eq [string]$SimulatorState.simulatorId -and
                [string]$runtime.Name -eq [string]$SimulatorState.runtimeIdentifier -and
                [string]$device.name -eq [string]$SimulatorState.simulatorName -and
                $device.isAvailable -eq $true -and [string]$device.state -eq 'Booted') {
                return $true
            }
        }
    }
    return $false
}

function Get-RunnerBundleId {
    # Confirm the built bundle identity before terminating the app between attempts.
    $runnerInfoPlist = Join-Path $simulatorAppPath 'Info.plist'
    if (-not (Test-Path -LiteralPath $runnerInfoPlist -PathType Leaf)) {
        throw "Built Runner app Info.plist is missing: '$runnerInfoPlist'."
    }
    $appBundleId = (& '/usr/libexec/PlistBuddy' -c 'Print :CFBundleIdentifier' $runnerInfoPlist | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($appBundleId) -or
        $appBundleId -notmatch '^[A-Za-z0-9]+([.-][A-Za-z0-9]+)+$') {
        throw "Built Runner app has an invalid CFBundleIdentifier '$appBundleId'."
    }
    return $appBundleId
}

function Invoke-UiCaptureDrive {
    param(
        [Parameter(Mandatory)][string] $SimulatorId,
        [Parameter(Mandatory)][string] $AppBundleId,
        [Parameter(Mandatory)][System.Diagnostics.Stopwatch] $PhaseClock,
        [Parameter(Mandatory)][int] $PhaseBudgetSeconds
    )
    # On the CI simulator `flutter drive` occasionally launches the app but never
    # discovers its Dart VM service and then waits until the phase budget is gone.
    # That single, recognizable state is retried once after a fresh app launch;
    # every other failure still fails the phase immediately.
    $vmServiceWait = [regex]'Waiting for VM Service port to be available'
    $vmServiceFound = [regex]'(?i)Connected to Flutter application|Dart VM [Ss]ervice (is listening|was found)|VM Service URL'
    Push-Location $mobileRoot
    try {
        for ($attempt = 1; $attempt -le 2; $attempt++) {
            Stop-SimulatorRunnerApp $SimulatorId $AppBundleId
            $commandBudget = [int][Math]::Floor($PhaseBudgetSeconds - $PhaseClock.Elapsed.TotalSeconds - 15)
            if ($commandBudget -lt 30) { throw 'UI capture has insufficient time remaining for the simulator test.' }
            $result = Invoke-ManagedProcessWithStallGuard $flutterCommand @(
                'drive',
                '--driver=test_driver/ui_design_driver.dart',
                '--target=integration_test/ui_design_test.dart',
                '-d', $SimulatorId,
                '--no-pub',
                '--verbose'
            ) $commandBudget "fixture-backed native iOS UI capture attempt=$attempt" `
                -StallStartPattern $vmServiceWait -StallEndPattern $vmServiceFound -StallTimeoutSeconds 120 `
                -WorkingDirectory $mobileRoot -OutputPreviewLimit 20000
            $cleanlyEnded = $result.TerminationConfirmed -and $result.OutputDrained
            if ($result.Stalled -and $cleanlyEnded -and $attempt -lt 2) {
                Write-Information "UI CAPTURE RETRY utc=$([DateTime]::UtcNow.ToString('o')) reason=vm_service_not_discovered remaining_seconds=$([int]($PhaseBudgetSeconds - $PhaseClock.Elapsed.TotalSeconds))" -InformationAction Continue
                continue
            }
            if ($result.Stalled -or $result.TimedOut -or -not $cleanlyEnded -or $result.ExitCode -ne 0) {
                throw 'Fixture-backed iOS UI capture failed or exceeded its remaining phase budget.'
            }
            break
        }
    }
    finally {
        Pop-Location
    }
}

function Assert-PngContent {
    param(
        [Parameter(Mandatory)][byte[]] $Bytes,
        [Parameter(Mandatory)][string] $Name
    )
    $signature = [byte[]](137, 80, 78, 71, 13, 10, 26, 10)
    for ($index = 0; $index -lt $signature.Length; $index++) {
        if ($Bytes[$index] -ne $signature[$index]) {
            throw "Required native UI screenshot '$Name.png' is not a PNG."
        }
    }
    if ([System.Text.Encoding]::ASCII.GetString($Bytes, 12, 4) -ne 'IHDR') {
        throw "Required native UI screenshot '$Name.png' has no PNG IHDR."
    }
    $width = [uint32]($Bytes[16] * 16777216 + $Bytes[17] * 65536 + $Bytes[18] * 256 + $Bytes[19])
    $height = [uint32]($Bytes[20] * 16777216 + $Bytes[21] * 65536 + $Bytes[22] * 256 + $Bytes[23])
    if ($width -lt 1 -or $height -lt 1 -or $width -gt 6000 -or $height -gt 12000) {
        throw "Required native UI screenshot '$Name.png' has unreasonable dimensions ${width}x${height}."
    }
}

function Assert-UiScreenshot {
    param(
        [Parameter(Mandatory)][string] $CaptureRoot,
        [Parameter(Mandatory)][string] $Name
    )
    $path = Join-Path $CaptureRoot "$Name.png"
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required native UI screenshot '$Name.png' is missing or empty."
    }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -lt 1000) {
        throw "Required native UI screenshot '$Name.png' is missing or empty."
    }
    Assert-PngContent $bytes $Name
}

function Invoke-UiCapturePhase {
    Assert-PinnedFlutter
    Assert-IosBuildPrerequisites
    $phaseClock = [System.Diagnostics.Stopwatch]::StartNew()
    $phaseBudgetSeconds = 690
    $simulatorState = Get-OwnedBootedSimulatorState
    $inventory = Get-UiCaptureSimulatorInventory ([string]$simulatorState.simulatorId) $phaseClock $phaseBudgetSeconds
    if (-not (Test-OwnedSimulatorBooted $inventory $simulatorState)) {
        throw 'The exact workflow-owned simulator is unavailable or not Booted; refusing UI capture.'
    }

    $expectedScreenshots = @(
        'tab-kalender', 'tab-checkin', 'tab-essen', 'tab-training', 'tab-mehr',
        'tab-dark-kalender', 'tab-dark-checkin', 'tab-dark-essen', 'tab-dark-training', 'tab-dark-mehr',
        'sheet-checkin', 'sheet-goal', 'date-picker', 'training-workout', 'training-minimized', 'editor-essen',
        'sheet-dark-checkin', 'editor-dark-essen'
    )
    $captureRoot = Join-Path $repositoryRoot 'artifacts/mobile/ui-captures'
    New-Item -ItemType Directory -Force -Path $captureRoot | Out-Null
    # Remove only the named generated outputs; a prior run must never make a
    # missing screenshot pass this verification phase.
    foreach ($name in $expectedScreenshots) {
        $path = Join-Path $captureRoot "$name.png"
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            Remove-Item -LiteralPath $path -Force
        }
    }

    $appBundleId = Get-RunnerBundleId
    Invoke-UiCaptureDrive $simulatorState.simulatorId $appBundleId $phaseClock $phaseBudgetSeconds
    foreach ($name in $expectedScreenshots) {
        Assert-UiScreenshot $captureRoot $name
    }
    Write-Information "UI CAPTURES READY count=$($expectedScreenshots.Count) simulator=$($simulatorState.simulatorName) udid=$($simulatorState.simulatorId) elapsed_seconds=$([Math]::Round($phaseClock.Elapsed.TotalSeconds, 2))" -InformationAction Continue
}

$phaseMap = [ordered]@{
    Toolchain = { Invoke-ToolchainPhase }
    FlutterChecks = { Invoke-FlutterChecksPhase }
    FlutterTests = { Invoke-FlutterTestsPhase }
    IosBuild = { Invoke-IosBuildPhase }
    SimulatorBoot = { Invoke-SimulatorBootPhase }
    SimulatorReady = { Invoke-SimulatorReadyPhase }
    NativeTests = { Invoke-NativeTestsPhase }
    UiCapture = { Invoke-UiCapturePhase }
}

if ($Phase -eq 'All') {
    foreach ($phaseName in @('Toolchain', 'FlutterChecks', 'FlutterTests')) {
        Invoke-Phase $phaseName $phaseMap[$phaseName]
    }
    if ($BuildIosSimulator) {
        # The build does not need a simulator; CI boots it on a second runner during the build.
        foreach ($phaseName in @('IosBuild', 'SimulatorBoot', 'SimulatorReady', 'NativeTests', 'UiCapture')) {
            Invoke-Phase $phaseName $phaseMap[$phaseName]
        }
    }
}
else {
    Invoke-Phase $Phase $phaseMap[$Phase]
}
