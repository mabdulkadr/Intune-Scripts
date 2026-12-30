<#
.SYNOPSIS
    Detection script for the Ensure-WindowsUpdateService Intune proactive remediation.

.DESCRIPTION
    Checks the Windows Update service (wuauserv). The device is compliant when
    the service is running and its startup type is not Disabled. A stopped
    service, or a service set to Disabled, means Windows Update cannot scan or
    install updates and the paired remediation should run.
    This script is strictly read-only and never changes anything.

    Exit contract:
      Exit 0 = compliant (service running and not Disabled)
      Exit 1 = non-compliant (service stopped or Disabled) or script error

    Errors exit with code 1 as well; the log line is prefixed with ERROR so the
    two cases can be told apart in the log file.

.EXAMPLE
    .\detect-Ensure-WindowsUpdateService.ps1
    Checks the state of the wuauserv service.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Log file: <SystemDrive>\IntuneLogs\Ensure-WindowsUpdateService\Ensure-WindowsUpdateService-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$SolutionName = 'Ensure-WindowsUpdateService'
$ScriptMode   = 'Detection'
$ServiceName  = 'wuauserv'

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

# ---------------------------------------------------------------------------
# Detection logic (read-only)
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $SolutionName detection for service '$ServiceName'."

    $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop
    if (-not $service) {
        Write-Log "Service '$ServiceName' was not found on this device." -Level 'ERROR'
        exit 1
    }

    Write-Log "Service state: $($service.State); Start mode: $($service.StartMode)."

    if ($service.State -eq 'Running' -and $service.StartMode -ne 'Disabled') {
        Write-Log 'Compliant: Windows Update service is running and not disabled.' -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log 'Non-compliant: Windows Update service is stopped or disabled. Remediation required.' -Level 'WARNING'
        exit 1
    }
}
catch {
    Write-Log "Detection failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
