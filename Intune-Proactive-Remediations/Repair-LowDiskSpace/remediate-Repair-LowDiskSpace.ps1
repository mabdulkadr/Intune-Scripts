<#
.SYNOPSIS
    Remediation script for the Repair-LowDiskSpace Intune proactive remediation.

.DESCRIPTION
    Frees space on the system drive by safely cleaning well-known temporary
    locations only:
      - The TEMP folder of the running context (%TEMP%)
      - C:\Windows\Temp
      - Files older than -MinFileAgeDays inside
        C:\Windows\SoftwareDistribution\Download (stale Windows Update cache)

    Nothing outside these three locations is touched. Locked or in-use files
    are skipped. The script never elevates itself: when the session is not
    running as Administrator it logs a clear message and exits with code 1.

    Exit contract:
      Exit 0 = success (post-check free space is at or above the threshold,
               or the drive was already above the threshold)
      Exit 1 = failure, not elevated, or post-check still below the threshold

.PARAMETER ThresholdGB
    Minimum free space, in GB, targeted on the system drive. Default: 10.

.PARAMETER MinFileAgeDays
    Only files older than this many days are removed from the Windows Update
    download cache. Temp folders are cleaned regardless of age. Default: 7.

.EXAMPLE
    .\remediate-Repair-LowDiskSpace.ps1
    Cleans the temporary locations with the default settings.

.EXAMPLE
    .\remediate-Repair-LowDiskSpace.ps1 -ThresholdGB 15 -MinFileAgeDays 14
    Targets 15 GB free space and only removes update cache files older than
    14 days.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Runs in the SYSTEM context via Intune Proactive Remediations.
    Idempotent: safe to run repeatedly; a second run simply finds less to clean.
    Log file: <SystemDrive>\IntuneLogs\Repair-LowDiskSpace\Repair-LowDiskSpace-Remediation.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [double]$ThresholdGB = 10,

    [Parameter(Mandatory = $false)]
    [int]$MinFileAgeDays = 7
)

$ErrorActionPreference = 'Stop'

$SolutionName = 'Repair-LowDiskSpace'
$ScriptMode   = 'Remediation'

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

function Get-SystemDriveFreeGB {
    $drive = [System.IO.DriveInfo]::new($env:SystemDrive.TrimEnd('\'))
    return [math]::Round($drive.AvailableFreeSpace / 1GB, 2)
}

function Clear-FolderContent {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $false)][datetime]$OlderThan
    )
    if (-not (Test-Path -Path $Path)) {
        Write-Log "Skipping missing folder: $Path"
        return 0
    }
    $items = Get-ChildItem -Path $Path -Recurse -Force -ErrorAction SilentlyContinue
    if ($OlderThan) {
        $items = $items | Where-Object { $_.LastWriteTime -lt $OlderThan }
    }
    $removed = 0
    foreach ($item in $items) {
        try {
            Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
            $removed++
        }
        catch {
            Write-Verbose "Skipped (locked or access denied): $($item.FullName)"
        }
    }
    Write-Log "Cleaned $Path : $removed item(s) removed."
    return $removed
}

# ---------------------------------------------------------------------------
# Remediation logic
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $SolutionName remediation. Threshold: $ThresholdGB GB, update cache min age: $MinFileAgeDays day(s)."

    # No self-elevation: check once at startup and exit clearly when not admin.
    $identity  = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log 'This remediation must run as Administrator (Intune SYSTEM context). Exiting without changes.' -Level 'ERROR'
        exit 1
    }

    $freeBefore = Get-SystemDriveFreeGB
    Write-Log "Free space before cleanup: $freeBefore GB."

    if ($freeBefore -ge $ThresholdGB) {
        Write-Log 'Drive is already above the threshold. Nothing to do.' -Level 'SUCCESS'
        exit 0
    }

    # 1. TEMP folder of the running context.
    if ($env:TEMP) { Clear-FolderContent -Path $env:TEMP | Out-Null }

    # 2. Windows Temp.
    Clear-FolderContent -Path (Join-Path -Path $env:SystemRoot -ChildPath 'Temp') | Out-Null

    # 3. Stale Windows Update download cache (old files only).
    $cutoff = (Get-Date).AddDays(-$MinFileAgeDays)
    $wuCache = Join-Path -Path $env:SystemRoot -ChildPath 'SoftwareDistribution\Download'
    Clear-FolderContent -Path $wuCache -OlderThan $cutoff | Out-Null

    $freeAfter = Get-SystemDriveFreeGB
    $freed = [math]::Round($freeAfter - $freeBefore, 2)
    Write-Log "Free space after cleanup: $freeAfter GB (freed $freed GB)."

    if ($freeAfter -ge $ThresholdGB) {
        Write-Log 'Post-check passed: free space is at or above the threshold.' -Level 'SUCCESS'
        exit 0
    }
    else {
        Write-Log 'Post-check: free space is still below the threshold after safe cleanup. Manual review is recommended.' -Level 'WARNING'
        exit 1
    }
}
catch {
    Write-Log "Remediation failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
