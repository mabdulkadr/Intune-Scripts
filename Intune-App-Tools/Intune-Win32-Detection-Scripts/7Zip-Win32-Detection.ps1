<#
.TITLE
    Detection - 7-Zip 26.06 (x64 edition)

.SYNOPSIS
    Detects the 64-bit 7-Zip 26.06 Win32 app installation.

.DESCRIPTION
    Win32 app custom detection script. Reads the 64-bit uninstall registry entry
    and the ProductVersion of 7z.exe, then reports one detection state. This script
    NEVER modifies the system: it only reads metadata. All findings are written to
    the console and to the Intune log.

    Win32 detection contract:
    Exit 0 = detected (7-Zip 26.06.00.0 or newer is installed)
    Exit 1 = not detected (missing, outdated, or unreadable - Intune installs the app)

.TAGS
    Detection,Win32,SevenZip

.PLATFORM
    Windows

.MINROLE
    Intune Service Administrator

.PERMISSIONS
    None (local SYSTEM context) - reads 7z.exe version metadata and the 64-bit uninstall key

.AUTHOR
    Mohammad Abdelkader Omar

.VERSION
    1.0.0

.CHANGELOG
    1.0.0 (2026-11-29)
    - Initial Win32 app detection release for 7-Zip 26.06 (x64 edition).

.LASTUPDATE
    2026-11-29

.EXAMPLE
    .\7Zip-Win32-Detection.ps1
    Returns exit 0 when 7-Zip 26.06 x64 is detected.

.EXAMPLE
    .\7Zip-Win32-Detection.ps1
    Returns exit 1 with a reason when 7-Zip is missing, older, or unreadable.

.NOTES
    - Runs in SYSTEM context as a Win32 app custom detection script.
    - The 64-bit registry view is opened explicitly, so the result is correct even
      if the Intune app is configured to run the script as a 32-bit process.
    - Read-only by definition: no registry writes and no process launches.
    - Logs: <SystemDrive>\IntuneLogs\SevenZip2606\SevenZip2606-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# ============================================================================
# CONFIGURATION
# ============================================================================

$SolutionName    = 'SevenZip2606'
$ScriptMode      = 'Detection'
$RequiredVersion = [version]'26.06.00.0'
$UninstallKey    = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\7-Zip'
$SevenZipPaths   = @(
    'C:\Program Files\7-Zip\7z.exe'
)
# NOTE: $script:SystemDrive / $script:LogRoot / $script:LogFile / $script:LogReady are
# initialized by the inlined canonical logging block below. Do not redeclare them here.

# ============================================================================
# LOGGING BLOCK (canonical: scripts/Write-Log.ps1, copied verbatim so this
# individually deployed Win32 detection script stays self-contained)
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
# Normalizes versions such as "26.06" to "26.06.00.0" before comparison.
# Returns an empty list when detected; reason strings otherwise. Never modifies the system.
# ============================================================================

function Get-NormalizedVersion {
    param([string]$Text)

    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $parts = $Text.Trim().Split('.')
    if ($parts.Count -gt 4) { $parts = $parts[0..3] }
    while ($parts.Count -lt 4) { $parts += '0' }

    foreach ($part in $parts) {
        if ($part -notmatch '^\d+$') { return $null }
    }

    try {
        return [version]::new([int]$parts[0], [int]$parts[1], [int]$parts[2], [int]$parts[3])
    }
    catch {
        return $null
    }
}

function Test-DetectionState {
    $reasons  = [System.Collections.Generic.List[string]]::new()
    $detected = $false

    # --- Check 1: 64-bit uninstall registry entry --------------------------
    try {
        $registryBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
            [Microsoft.Win32.RegistryHive]::LocalMachine,
            [Microsoft.Win32.RegistryView]::Registry64)
        try {
            $uninstallKey = $registryBase.OpenSubKey($UninstallKey)
            if ($null -eq $uninstallKey) {
                $reasons.Add('64-bit uninstall entry not found: 7-Zip')
            }
            else {
                $rawVersion = [string]$uninstallKey.GetValue('Version')
                if ([string]::IsNullOrWhiteSpace($rawVersion)) {
                    $rawVersion = [string]$uninstallKey.GetValue('DisplayVersion')
                }
                $parsed = Get-NormalizedVersion -Text $rawVersion
                if ($null -eq $parsed) {
                    $reasons.Add("Unparseable 7-Zip registry version '${rawVersion}'")
                }
                elseif ($parsed -ge $RequiredVersion) {
                    Write-Log -Message "Registry reports 7-Zip ${parsed}" -Level 'DEBUG'
                    $detected = $true
                }
                else {
                    $reasons.Add("Registry reports 7-Zip ${parsed}, older than required ${RequiredVersion}")
                }
                $uninstallKey.Dispose()
            }
        }
        finally {
            $registryBase.Dispose()
        }
    }
    catch {
        $reasons.Add("Cannot read 64-bit uninstall registry: $($_.Exception.Message)")
    }

    # --- Check 2: 7z.exe ProductVersion ------------------------------------
    foreach ($sevenZipPath in $SevenZipPaths) {
        if (-not (Test-Path -LiteralPath $sevenZipPath -PathType Leaf)) {
            $reasons.Add("Not present: ${sevenZipPath}")
            continue
        }

        try {
            $productVersion = (Get-Item -LiteralPath $sevenZipPath -ErrorAction Stop).VersionInfo.ProductVersion
        }
        catch {
            $reasons.Add("Cannot read version metadata from ${sevenZipPath}: $($_.Exception.Message)")
            continue
        }

        $parsed = Get-NormalizedVersion -Text ([string]$productVersion)
        if ($null -eq $parsed) {
            $reasons.Add("Unparseable 7-Zip version '${productVersion}' at ${sevenZipPath}")
            continue
        }

        Write-Log -Message "Found 7-Zip ${parsed} at ${sevenZipPath}" -Level 'DEBUG'
        if ($parsed -ge $RequiredVersion) {
            $detected = $true
        }
        else {
            $reasons.Add("7-Zip ${parsed} at ${sevenZipPath} is older than required ${RequiredVersion}")
        }
    }

    if ($detected) { return @() }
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

    $reasons = Test-DetectionState

    if ($reasons.Count -eq 0) {
        Finish-Script -ExitCode 0 -Message "Detected - 7-Zip ${RequiredVersion} or newer is installed" -Level 'SUCCESS'
    }

    foreach ($reason in $reasons) {
        Write-Output $reason
        Write-Log -Message "Not detected: ${reason}" -Level 'WARNING'
    }
    Finish-Script -ExitCode 1 -Message "Not detected - $($reasons.Count) condition(s) found" -Level 'WARNING'
}
catch {
    $reason = "Not detected - detection script error: $($_.Exception.Message)"
    Write-Output $reason
    Finish-Script -ExitCode 1 -Message $reason -Level 'ERROR'
}
