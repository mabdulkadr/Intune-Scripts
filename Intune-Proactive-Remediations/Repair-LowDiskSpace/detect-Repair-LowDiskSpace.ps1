<#
.SYNOPSIS
    Detection script for the Repair-LowDiskSpace Intune proactive remediation.

.DESCRIPTION
    Checks the free space on the system drive. The device is compliant when the
    free space is at or above the -ThresholdGB parameter (default 10 GB).
    This script is strictly read-only and never deletes or changes anything.

    Exit contract:
      Exit 0 = compliant (free space is at or above the threshold)
      Exit 1 = non-compliant (free space below the threshold) or script error

    Errors exit with code 1 as well; the log line is prefixed with ERROR so the
    two cases can be told apart in the log file.

.PARAMETER ThresholdGB
    Minimum free space, in GB, required on the system drive. Default: 10.

.EXAMPLE
    .\detect-Repair-LowDiskSpace.ps1
    Checks the system drive against the default 10 GB threshold.

.EXAMPLE
    .\detect-Repair-LowDiskSpace.ps1 -ThresholdGB 15
    Checks the system drive against a 15 GB threshold.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Log file: <SystemDrive>\IntuneLogs\Repair-LowDiskSpace\Repair-LowDiskSpace-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [double]$ThresholdGB = 10
)

$ErrorActionPreference = 'Stop'

$SolutionName = 'Repair-LowDiskSpace'
$ScriptMode   = 'Detection'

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
    Write-Log "Starting $SolutionName detection. Threshold: $ThresholdGB GB free space required."

    $systemDriveLetter = $env:SystemDrive.TrimEnd('\')
    $drive = [System.IO.DriveInfo]::new($systemDriveLetter)
    if (-not $drive.IsReady) {
        Write-Log "System drive $systemDriveLetter is not ready." -Level 'ERROR'
        exit 1
    }

    $freeGB  = [math]::Round($drive.AvailableFreeSpace / 1GB, 2)
    $totalGB = [math]::Round($drive.TotalSize / 1GB, 2)
    Write-Log "System drive $systemDriveLetter : $freeGB GB free of $totalGB GB total."

    if ($freeGB -ge $ThresholdGB) {
        Write-Log "Compliant: free space is at or above the threshold." -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log "Non-compliant: free space is below the threshold. Remediation required." -Level 'WARNING'
        exit 1
    }
}
catch {
    Write-Log "Detection failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
