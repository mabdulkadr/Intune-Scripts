<#
.SYNOPSIS
    Remediation script for the Repair-WindowsTimeSync Intune proactive remediation.

.DESCRIPTION
    Repairs Windows time synchronisation:
      1. Pre-check: reads the W32Time service state.
      2. Fix: if the service is Disabled, sets it to Automatic; starts the
         service when stopped; then forces a resync with "w32tm /resync".
      3. Post-verify: re-reads the phase offset and confirms the drift is
         within the -MaxDriftSeconds threshold (default 120 seconds). When
         the offset cannot be parsed, a successful resync command plus a
         running service is accepted and logged as a warning.

    The existing NTP source configuration is never changed. The script never
    elevates itself: when the session is not running as Administrator it logs
    a clear message and exits with code 1.

    Exit contract:
      Exit 0 = success (service running and drift within the threshold)
      Exit 1 = failure, not elevated, or post-verify failed

.PARAMETER MaxDriftSeconds
    Maximum allowed absolute clock drift, in seconds, for the post-verify
    check. Default: 120.

.EXAMPLE
    .\remediate-Repair-WindowsTimeSync.ps1
    Starts W32Time if needed, forces a resync, and verifies the drift.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Idempotent: safe to run repeatedly; resync on a healthy clock is a no-op.
    Log file: <SystemDrive>\IntuneLogs\Repair-WindowsTimeSync\Repair-WindowsTimeSync-Remediation.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [int]$MaxDriftSeconds = 120
)

$ErrorActionPreference = 'Stop'

$SolutionName = 'Repair-WindowsTimeSync'
$ScriptMode   = 'Remediation'
$ServiceName  = 'W32Time'

# ---------------------------------------------------------------------------
# Logging: write to <SystemDrive>\IntuneLogs\<Solution>; if the folder cannot
# be created, fall back to console output only (never fail because of logging).
# ---------------------------------------------------------------------------
$script:LogFile = $null
try {
    $logFolder = Join-Path -Path $env:SystemDrive -ChildPath "IntuneLogs\$SolutionName"
    if (-not (Test-Path -Path $logFolder)) {
        New-Item -Path $logFolder -ItemType Directory -Force | Out-Null
    }
    $script:LogFile = Join-Path -Path $logFolder -ChildPath "$SolutionName-$ScriptMode.txt"
}
catch {
    $script:LogFile = $null
}

function Write-Log {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [Parameter(Mandatory = $false)][string]$Level = 'INFO'
    )
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Write-Output $line
    if ($script:LogFile) {
        try { Add-Content -Path $script:LogFile -Value $line -ErrorAction Stop } catch { Write-Verbose 'Log write failed; continuing without file logging.' }
    }
}

function Get-PhaseOffset {
    # Returns the absolute phase offset in seconds from w32tm, or $null when
    # the value cannot be read or parsed. Read-only query.
    try {
        $output = & w32tm.exe /query /status 2>$null | Out-String
        if ($output -match 'Phase Offset:\s*(-?[0-9]+(?:\.[0-9]+)?)') {
            return [math]::Abs([double]$Matches[1])
        }
        return $null
    }
    catch {
        Write-Verbose "w32tm status query failed: $($_.Exception.Message)"
        return $null
    }
}

# ---------------------------------------------------------------------------
# Remediation logic
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $SolutionName remediation. Max drift allowed: $MaxDriftSeconds second(s)."

    # No self-elevation: check once at startup and exit clearly when not admin.
    $identity  = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log 'This remediation must run as Administrator (Intune SYSTEM context). Exiting without changes.' -Level 'ERROR'
        exit 1
    }

    # Pre-check.
    $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop
    if (-not $service) {
        Write-Log "Service '$ServiceName' was not found on this device." -Level 'ERROR'
        exit 1
    }
    Write-Log "Pre-check: state = $($service.State); start mode = $($service.StartMode)."

    # Fix step 1: make sure the service can run and is running.
    if ($service.StartMode -eq 'Disabled') {
        Set-Service -Name $ServiceName -StartupType Automatic -ErrorAction Stop
        Write-Log 'Startup type set to Automatic.'
    }
    if ($service.State -ne 'Running') {
        Start-Service -Name $ServiceName -ErrorAction Stop
        Write-Log 'Service start requested.'
        Start-Sleep -Seconds 3
    }

    # Fix step 2: force a resync against the configured time source.
    $resyncOutput = & w32tm.exe /resync /force 2>&1 | Out-String
    Write-Log "w32tm /resync output: $($resyncOutput.Trim())"
    if ($LASTEXITCODE -ne 0) {
        Write-Log 'The resync command reported a failure.' -Level 'ERROR'
        exit 1
    }
    Start-Sleep -Seconds 3

    # Post-verify.
    $after = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop
    if ($after.State -ne 'Running') {
        Write-Log 'Post-verify failed: W32Time is not running after the fix.' -Level 'ERROR'
        exit 1
    }
    $drift = Get-PhaseOffset
    if ($null -eq $drift) {
        Write-Log 'Post-verify: phase offset could not be determined, but the resync succeeded and the service is running.' -Level 'WARNING'
        exit 0
    }
    Write-Log "Post-verify drift: $drift second(s)."
    if ($drift -le $MaxDriftSeconds) {
        Write-Log 'Remediation succeeded: clock drift is within the threshold.' -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log 'Remediation failed: drift is still above the threshold after resync.' -Level 'ERROR'
        exit 1
    }
}
catch {
    Write-Log "Remediation failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
