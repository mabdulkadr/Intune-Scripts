<#
.TITLE
    Detection - Google Chrome Minimum Version

.SYNOPSIS
    Checks whether an installed Google Chrome build meets the required minimum version.

.DESCRIPTION
    Win32 app custom detection script. Reads the ProductVersion of every known
    chrome.exe location and reports one detection state. This script NEVER modifies
    the system: it only reads file metadata. All findings are written to the console
    and to the Intune log.

    Win32 detection contract:
    Exit 0 = detected (Chrome at the required version or newer)
    Exit 1 = not detected (missing, outdated, or unreadable - Intune installs the app)

.TAGS
    Detection,Win32,Chrome

.PLATFORM
    Windows

.MINROLE
    Intune Service Administrator

.PERMISSIONS
    None (local SYSTEM context) - reads chrome.exe version metadata only

.AUTHOR
    Mohammad Abdelkader Omar

.VERSION
    1.1.0

.CHANGELOG
    1.1.0 (2026-11-29)
    - Win32 app detection profile: removed remediation-pair fields and mapped
      every failure to exit 1 (not detected) with a reason.
    1.0.0 (2026-11-29)
    - Initial release with canonical Intune detection and 0/1/2 exit contract.

.LASTUPDATE
    2026-11-29

.EXAMPLE
    .\GoogleChrome-Win32-Detection.ps1
    Returns exit 0 when Chrome meets the required version (app detected).

.EXAMPLE
    .\GoogleChrome-Win32-Detection.ps1
    Returns exit 1 with a reason when Chrome is missing, outdated, or unreadable.

.NOTES
    - Runs in SYSTEM context as a Win32 app custom detection script.
    - Read-only by definition: no registry writes and no process launches.
    - Logs: <SystemDrive>\IntuneLogs\ChromeMinVersion\ChromeMinVersion-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# ============================================================================
# CONFIGURATION
# ============================================================================

$SolutionName    = 'ChromeMinVersion'
$ScriptMode      = 'Detection'
$RequiredVersion = [version]'158.0.8127.89'
$ChromePaths     = @(
    'C:\Program Files\Google\Chrome\Application\chrome.exe',
    'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
)
# NOTE: $script:SystemDrive / $script:LogRoot / $script:LogFile / $script:LogReady are
# initialized by the inlined canonical logging block below. Do not redeclare them here.

# ============================================================================
# LOGGING BLOCK (canonical: scripts/Write-Log.ps1, copied verbatim so this
# individually deployed Intune script stays self-contained - Hardcoded Rule 4)
# ============================================================================

# --- Logging (CLI Configuration) --------------------------------------------
$script:SystemDrive = if ($env:SystemDrive) { $env:SystemDrive.TrimEnd('\') } else {
    [System.IO.Path]::GetPathRoot($env:SystemRoot).TrimEnd('\')
}
$script:LogRoot  = $null
$script:LogFile  = $null
$script:LogReady = $false

function Initialize-Log {
    [CmdletBinding()]
    param(
        [string]$SolutionName = 'EnterpriseAdminTool',
        [string]$ScriptMode = 'run',
        [ValidateSet('Intune', 'General')]
        [string]$Type = 'General'
    )

    try {
        if ($Type -eq 'Intune') {
            $script:LogRoot = Join-Path $script:SystemDrive "IntuneLogs\$SolutionName"
            $script:LogFile = Join-Path $script:LogRoot "$SolutionName-$ScriptMode.txt"
        } else {
            $script:LogRoot = Join-Path $env:ProgramData "$SolutionName\Logs"
            $script:LogFile = Join-Path $script:LogRoot "$SolutionName`_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
        }

        if (-not (Test-Path -LiteralPath $script:LogRoot)) {
            $null = [System.IO.Directory]::CreateDirectory($script:LogRoot)
        }
        if (-not (Test-Path -LiteralPath $script:LogFile)) {
            $null = [System.IO.File]::Create($script:LogFile).Dispose()
        }

        $script:LogReady = $true
        return $true
    }
    catch {
        Write-Host "Log initialization failed: $($_.Exception.Message)" -ForegroundColor Red
        $script:LogReady = $false
        return $false
    }
}

function Write-Banner {
    [CmdletBinding()]
    [Alias('Show-Banner')]
    param()

    $title      = '{0} | {1} | {2}' -f $SolutionName, $ScriptMode, (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $bannerLine = '=' * 78
    $lines      = @('', $bannerLine, $title, $bannerLine)

    foreach ($line in $lines) {
        if ($line -eq $title) {
            Write-Host $line -ForegroundColor White
        } else {
            Write-Host $line -ForegroundColor DarkGray
        }

        if ($script:LogReady -and $script:LogFile) {
            Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue -WhatIf:$false
        }
    }
}

function Write-Log {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [AllowEmptyString()]
        [string]$Message = "",
        [ValidateSet("INFO", "SUCCESS", "WARNING", "ERROR", "DEBUG")]
        [string]$Level = "INFO"
    )

    if ([string]::IsNullOrEmpty($Message)) { return }

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $fileLine  = "[$timestamp] [$Level] $Message"

    $color = switch ($Level) {
        "DEBUG"   { "DarkGray" }
        "INFO"    { "Cyan" }
        "SUCCESS" { "Green" }
        "WARNING" { "Yellow" }
        "ERROR"   { "Red" }
    }
    Write-Host $Message -ForegroundColor $color

    if ($script:LogReady -and $script:LogFile) {
        Add-Content -LiteralPath $script:LogFile -Value $fileLine -Encoding UTF8 -ErrorAction SilentlyContinue -WhatIf:$false
    }
}

function Write-Summary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$Results
    )

    $results = @($Results | Where-Object { $null -ne $_ })
    $ok      = @($results | Where-Object { $_.Success -and -not $_.Skipped }).Count
    $skipped = @($results | Where-Object { $_.Skipped }).Count
    $failed  = @($results | Where-Object { -not $_.Success }).Count

    $summary      = if ($failed -gt 0) { "FAILED" } elseif ($skipped -gt 0 -and $ok -eq 0) { "SKIPPED" } else { "OK" }
    $colorSummary = if ($failed -gt 0) { 'Red' } elseif ($skipped -gt 0 -and $ok -eq 0) { 'Yellow' } else { 'Green' }

    Write-Host ("  Summary : {0} ok, {1} skipped, {2} failed  ->  {3}" -f $ok, $skipped, $failed, $summary) -ForegroundColor $colorSummary

    $maxLen = 4
    if ($results.Count -gt 0) {
        $maxLen = [Math]::Max(($results | ForEach-Object { $_.Target.Length } | Measure-Object -Maximum).Maximum, 4)
    }
    Write-Host ("  {0,-$($maxLen + 2)} {1,-9} {2,-9} {3}" -f 'Target', 'Result', 'Skipped', 'Error') -ForegroundColor DarkGray
    Write-Host ("  {0}" -f ('-' * ($maxLen + 35))) -ForegroundColor DarkGray

    foreach ($r in $results) {
        if     ($r.Success) { $color = 'Green';  $resultText = 'OK' }
        elseif ($r.Skipped) { $color = 'Yellow'; $resultText = 'SKIPPED' }
        else                { $color = 'Red';    $resultText = 'FAILED' }
        $skippedText = if ($r.Skipped) { 'yes' } else { 'no' }
        $errorText   = if ($r.Error) { $r.Error } else { '' }
        Write-Host ("  {0,-$($maxLen + 2)} {1,-9} {2,-9} {3}" -f $r.Target, $resultText, $skippedText, $errorText) -ForegroundColor $color
    }
}

function Finish-Script {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [int]$ExitCode,
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [ValidateSet("INFO", "SUCCESS", "WARNING", "ERROR", "DEBUG")]
        [string]$Level = "INFO",
        [switch]$NoExit
    )

    Write-Log -Message $Message -Level $Level
    if (-not $NoExit) {
        exit $ExitCode
    }
}

# ============================================================================
# DETECTION LOGIC
# Returns a list of reason strings; empty list = compliant. Never modifies the system.
# ============================================================================

function Test-ComplianceState {
    $reasons = [System.Collections.Generic.List[string]]::new()
    $found   = $false

    foreach ($chromePath in $ChromePaths) {
        if (-not (Test-Path -LiteralPath $chromePath -PathType Leaf)) {
            Write-Log -Message "Not present: $chromePath" -Level 'DEBUG'
            continue
        }

        $found = $true
        try {
            $productVersion = (Get-Item -LiteralPath $chromePath -ErrorAction Stop).VersionInfo.ProductVersion
        }
        catch {
            $reasons.Add("Cannot read version metadata from ${chromePath}: $($_.Exception.Message)")
            continue
        }

        [version]$installedVersion = $null
        if (-not [version]::TryParse($productVersion, [ref]$installedVersion)) {
            $reasons.Add("Unparseable Chrome version '${productVersion}' at ${chromePath}")
            continue
        }

        Write-Log -Message "Found Chrome ${installedVersion} at ${chromePath}" -Level 'DEBUG'

        if ($installedVersion -ge $RequiredVersion) {
            return @()
        }
        $reasons.Add("Chrome ${installedVersion} at ${chromePath} is older than required ${RequiredVersion}")
    }

    if (-not $found) {
        $reasons.Add('Google Chrome was not found at any expected installation path')
    }

    return @($reasons)
}

# ============================================================================
# MAIN
# Win32 detection flow: init -> banner -> detection -> exit 0 detected / 1 not detected.
# ============================================================================

try {
    $null = Initialize-Log -SolutionName $SolutionName -ScriptMode $ScriptMode -Type 'Intune'
    Write-Banner
    Write-Log -Message "Detection started - required version ${RequiredVersion}" -Level 'INFO'

    $reasons = Test-ComplianceState

    if ($reasons.Count -eq 0) {
        Finish-Script -ExitCode 0 -Message "Compliant - Chrome ${RequiredVersion} or newer is installed" -Level 'SUCCESS'
    }

    foreach ($reason in $reasons) {
        Write-Output $reason
        Write-Log -Message "Non-compliant: ${reason}" -Level 'WARNING'
    }
    Finish-Script -ExitCode 1 -Message "Non-compliant - $($reasons.Count) condition(s) found" -Level 'WARNING'
}
catch {
    $reason = "Not detected - detection script error: $($_.Exception.Message)"
    Write-Output $reason
    Finish-Script -ExitCode 1 -Message $reason -Level 'ERROR'
}
