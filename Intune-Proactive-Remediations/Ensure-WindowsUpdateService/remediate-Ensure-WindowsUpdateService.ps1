<#
.SYNOPSIS
    Remediation script for the Ensure-WindowsUpdateService Intune proactive remediation.

.DESCRIPTION
    Repairs the Windows Update service (wuauserv) state:
      1. Pre-check: reads the current state and startup type.
      2. Fix: sets the startup type to Manual (the Windows default, so the
         service still starts on demand) and starts the service.
      3. Post-verify: re-reads the service and confirms it is running.

    The script never elevates itself: when the session is not running as
    Administrator it logs a clear message and exits with code 1.

    Exit contract:
      Exit 0 = success (service running after the fix, or already running)
      Exit 1 = failure, not elevated, or post-verify failed

.EXAMPLE
    .\remediate-Ensure-WindowsUpdateService.ps1
    Sets wuauserv to Manual startup and starts it, then verifies the state.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Idempotent: safe to run repeatedly; a healthy service is left untouched.
    Log file: <SystemDrive>\IntuneLogs\Ensure-WindowsUpdateService\Ensure-WindowsUpdateService-Remediation.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$SolutionName = 'Ensure-WindowsUpdateService'
$ScriptMode   = 'Remediation'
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

function Get-ServiceState {
    return Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop
}

# ---------------------------------------------------------------------------
# Remediation logic
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $SolutionName remediation for service '$ServiceName'."

    # No self-elevation: check once at startup and exit clearly when not admin.
    $identity  = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log 'This remediation must run as Administrator (Intune SYSTEM context). Exiting without changes.' -Level 'ERROR'
        exit 1
    }

    # Pre-check.
    $service = Get-ServiceState
    if (-not $service) {
        Write-Log "Service '$ServiceName' was not found on this device." -Level 'ERROR'
        exit 1
    }
    Write-Log "Pre-check: state = $($service.State); start mode = $($service.StartMode)."

    if ($service.State -eq 'Running' -and $service.StartMode -ne 'Disabled') {
        Write-Log 'Service is already healthy. Nothing to do.' -Level 'SUCCESS'
        exit 0
    }

    # Fix: Manual startup (Windows default) and start the service.
    if ($service.StartMode -eq 'Disabled') {
        Set-Service -Name $ServiceName -StartupType Manual -ErrorAction Stop
        Write-Log 'Startup type set to Manual.'
    }
    if ($service.State -ne 'Running') {
        Start-Service -Name $ServiceName -ErrorAction Stop
        Write-Log 'Service start requested.'
    }

    # Post-verify.
    Start-Sleep -Seconds 3
    $after = Get-ServiceState
    Write-Log "Post-verify: state = $($after.State); start mode = $($after.StartMode)."
    if ($after.State -eq 'Running' -and $after.StartMode -ne 'Disabled') {
        Write-Log 'Remediation succeeded: Windows Update service is running.' -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log 'Remediation failed: service is not running after the fix.' -Level 'ERROR'
        exit 1
    }
}
catch {
    Write-Log "Remediation failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
