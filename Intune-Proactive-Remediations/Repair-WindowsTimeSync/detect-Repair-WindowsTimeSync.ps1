<#
.SYNOPSIS
    Detection script for the Repair-WindowsTimeSync Intune proactive remediation.

.DESCRIPTION
    Checks the Windows Time service (W32Time) and the clock drift:
      - The W32Time service must be running.
      - The phase offset reported by "w32tm /query /status" must be within
        the -MaxDriftSeconds threshold (default 120 seconds).

    When the phase offset cannot be parsed (for example on a workgroup device
    that has never synchronised), the detection falls back to the service
    state only and logs a warning. This script is strictly read-only; the
    "w32tm /query" commands never change the clock.

    Exit contract:
      Exit 0 = compliant (service running and drift within the threshold)
      Exit 1 = non-compliant (service stopped or drift too large) or error

    Errors exit with code 1 as well; the log line is prefixed with ERROR so the
    two cases can be told apart in the log file.

.PARAMETER MaxDriftSeconds
    Maximum allowed absolute clock drift, in seconds. Default: 120.

.EXAMPLE
    .\detect-Repair-WindowsTimeSync.ps1
    Checks W32Time and the clock drift against the default 120 second limit.

.EXAMPLE
    .\detect-Repair-WindowsTimeSync.ps1 -MaxDriftSeconds 60
    Uses a stricter 60 second drift limit.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Log file: <SystemDrive>\IntuneLogs\Repair-WindowsTimeSync\Repair-WindowsTimeSync-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [int]$MaxDriftSeconds = 120
)

$ErrorActionPreference = 'Stop'

$SolutionName = 'Repair-WindowsTimeSync'
$ScriptMode   = 'Detection'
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
# Detection logic (read-only)
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $SolutionName detection. Max drift allowed: $MaxDriftSeconds second(s)."

    $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop
    if (-not $service) {
        Write-Log "Service '$ServiceName' was not found on this device." -Level 'ERROR'
        exit 1
    }
    Write-Log "W32Time state: $($service.State); Start mode: $($service.StartMode)."

    if ($service.State -ne 'Running') {
        Write-Log 'Non-compliant: Windows Time service is not running. Remediation required.' -Level 'WARNING'
        exit 1
    }

    $drift = Get-PhaseOffset
    if ($null -eq $drift) {
        Write-Log 'Phase offset could not be determined; service is running, treating the device as compliant (service-only check).' -Level 'WARNING'
        exit 0
    }

    Write-Log "Current clock drift (phase offset): $drift second(s)."
    if ($drift -le $MaxDriftSeconds) {
        Write-Log 'Compliant: drift is within the threshold.' -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log 'Non-compliant: drift exceeds the threshold. Remediation required.' -Level 'WARNING'
        exit 1
    }
}
catch {
    Write-Log "Detection failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
