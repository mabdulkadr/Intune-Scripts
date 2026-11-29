<#
.TITLE
    Detection - Notepad++ 8.9.9.1 (x64)

.SYNOPSIS
    Detects the 64-bit Notepad++ 8.9.9.1 Win32 app installation.

.DESCRIPTION
    Win32 app custom detection script. Reads the uninstall registry entries in both
    registry views and the ProductVersion of notepad++.exe, then reports one
    detection state. This script NEVER modifies the system: it only reads metadata.
    All findings are written to the console and to the Intune log.

    Notepad++ often reports a three-part DisplayVersion (8.9.9) while the app version
    is four-part (8.9.9.1), so a reported version without a revision is accepted when
    its major/minor/build match the required version.

    Win32 detection contract:
    Exit 0 = detected (Notepad++ 8.9.9.1 or newer is installed)
    Exit 1 = not detected (missing, outdated, or unreadable - Intune installs the app)

.TAGS
    Detection,Win32,NotepadPlusPlus

.PLATFORM
    Windows

.MINROLE
    Intune Service Administrator

.PERMISSIONS
    None (local SYSTEM context) - reads notepad++.exe version metadata and uninstall keys

.AUTHOR
    Mohammad Abdelkader Omar

.VERSION
    1.0.0

.CHANGELOG
    1.0.0 (2026-11-29)
    - Initial Win32 app detection release for Notepad++ 8.9.9.1 (x64).

.LASTUPDATE
    2026-11-29

.EXAMPLE
    .\NotepadPlusPlus-Win32-Detection.ps1
    Returns exit 0 when Notepad++ 8.9.9.1 x64 is detected.

.EXAMPLE
    .\NotepadPlusPlus-Win32-Detection.ps1
    Returns exit 1 with a reason when Notepad++ is missing, older, or unreadable.

.NOTES
    - Runs in SYSTEM context as a Win32 app custom detection script.
    - Both registry views are probed explicitly, so the result is correct even if
      the Intune app is configured to run the script as a 32-bit process.
    - Read-only by definition: no registry writes and no process launches.
    - Logs: <SystemDrive>\IntuneLogs\NotepadPlusPlus\NotepadPlusPlus-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# ============================================================================
# CONFIGURATION
# ============================================================================

$SolutionName     = 'NotepadPlusPlus'
$ScriptMode       = 'Detection'
$RequiredVersion  = [version]'8.9.9.1'
$UninstallKeys    = @(
    'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Notepad++',
    'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Notepad++ (64-bit x64)'
)
$NotepadPaths     = @(
    'C:\Program Files\Notepad++\notepad++.exe'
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
# A reported version with no revision (e.g. "8.9.9") is accepted when its
# major/minor/build match the required version. Returns an empty list when
# detected; reason strings otherwise. Never modifies the system.
# ============================================================================

function Test-VersionAtLeast {
    param(
        [string]$Reported,
        [version]$Required
    )

    if ([string]::IsNullOrWhiteSpace($Reported)) { return $false }
    $segments = $Reported.Trim().Split('.')
    foreach ($segment in $segments) {
        if ($segment -notmatch '^\d+$') { return $false }
    }

    $values = @($segments | ForEach-Object { [int]$_ })
    while ($values.Count -lt 3) { $values += 0 }

    $requiredValues = @($Required.Major, $Required.Minor, $Required.Build, $Required.Revision)
    for ($index = 0; $index -lt 3; $index++) {
        if ($values[$index] -gt $requiredValues[$index]) { return $true }
        if ($values[$index] -lt $requiredValues[$index]) { return $false }
    }
    if ($values.Count -ge 4 -and $values[3] -lt $requiredValues[3]) { return $false }
    return $true
}

function Test-DetectionState {
    $reasons  = [System.Collections.Generic.List[string]]::new()
    $detected = $false
    $registryFound = $false

    # --- Check 1: uninstall registry entries in both views -----------------
    foreach ($view in @([Microsoft.Win32.RegistryView]::Registry64, [Microsoft.Win32.RegistryView]::Registry32)) {
        try {
            $registryBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
                [Microsoft.Win32.RegistryHive]::LocalMachine, $view)
            try {
                foreach ($uninstallKeyPath in $UninstallKeys) {
                    $uninstallKey = $registryBase.OpenSubKey($uninstallKeyPath)
                    if ($null -eq $uninstallKey) { continue }

                    $registryFound = $true
                    $rawVersion = [string]$uninstallKey.GetValue('Version')
                    if ([string]::IsNullOrWhiteSpace($rawVersion)) {
                        $rawVersion = [string]$uninstallKey.GetValue('DisplayVersion')
                    }
                    $uninstallKey.Dispose()

                    if (Test-VersionAtLeast -Reported $rawVersion -Required $RequiredVersion) {
                        Write-Log -Message "Registry (${view}) reports Notepad++ ${rawVersion}" -Level 'DEBUG'
                        $detected = $true
                    }
                    else {
                        $reasons.Add("Registry (${view}) reports Notepad++ '${rawVersion}', older than required ${RequiredVersion}")
                    }
                }
            }
            finally {
                $registryBase.Dispose()
            }
        }
        catch {
            $reasons.Add("Cannot read ${view} uninstall registry: $($_.Exception.Message)")
        }
    }

    if (-not $registryFound) {
        $reasons.Add('No Notepad++ uninstall entry found in either registry view')
    }

    # --- Check 2: notepad++.exe ProductVersion -----------------------------
    foreach ($notepadPath in $NotepadPaths) {
        if (-not (Test-Path -LiteralPath $notepadPath -PathType Leaf)) {
            $reasons.Add("Not present: ${notepadPath}")
            continue
        }

        try {
            $productVersion = (Get-Item -LiteralPath $notepadPath -ErrorAction Stop).VersionInfo.ProductVersion
        }
        catch {
            $reasons.Add("Cannot read version metadata from ${notepadPath}: $($_.Exception.Message)")
            continue
        }

        if (Test-VersionAtLeast -Reported ([string]$productVersion) -Required $RequiredVersion) {
            Write-Log -Message "Found Notepad++ ${productVersion} at ${notepadPath}" -Level 'DEBUG'
            $detected = $true
        }
        else {
            $reasons.Add("Notepad++ ${productVersion} at ${notepadPath} is older than required ${RequiredVersion}")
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
        Finish-Script -ExitCode 0 -Message "Detected - Notepad++ ${RequiredVersion} or newer is installed" -Level 'SUCCESS'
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
