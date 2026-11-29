<#
.TITLE
    Detection - Java 8 Update 513 (x32)

.SYNOPSIS
    Detects the 32-bit Java 8 Update 513 Win32 app installation.

.DESCRIPTION
    Win32 app custom detection script. Enumerates 32-bit (WOW6432Node) uninstall registry entries
    for "Java 8 Update nnn" and the Java folders under C:\Program Files (x86)\Java, then
    reports one detection state. This script NEVER modifies the system: it only
    reads metadata. All findings are written to the console and to the Intune log.

    Win32 detection contract:
    Exit 0 = detected (Java 8 update 513 or newer is installed)
    Exit 1 = not detected (missing, outdated, or unreadable - Intune installs the app)

.TAGS
    Detection,Win32,Java

.PLATFORM
    Windows

.MINROLE
    Intune Service Administrator

.PERMISSIONS
    None (local SYSTEM context) - reads uninstall registry and Java folder names

.AUTHOR
    Mohammad Abdelkader Omar

.VERSION
    1.0.0

.CHANGELOG
    1.0.0 (2026-11-29)
    - Initial Win32 app detection release for Java 8 Update 513 (x32).

.LASTUPDATE
    2026-11-29

.EXAMPLE
    .\Java8-x86-Win32-Detection.ps1
    Returns exit 0 when Java 8 update 513 (32-bit) is detected.

.EXAMPLE
    .\Java8-x86-Win32-Detection.ps1
    Returns exit 1 with a reason when Java 8 is missing, older, or unreadable.

.NOTES
    - Runs in SYSTEM context as a Win32 app custom detection script.
    - The 32-bit registry view is opened explicitly, so the result is correct regardless
      of the "Run script as 32-bit process" setting.
    - Read-only by definition: no registry writes and no process launches.
    - Logs: <SystemDrive>\IntuneLogs\Java8U513X32\Java8U513X32-Detection.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# ============================================================================
# CONFIGURATION
# ============================================================================

$SolutionName  = 'Java8U513X32'
$ScriptMode    = 'Detection'
$RequiredUpdate = 513
$RegistryView  = [Microsoft.Win32.RegistryView]::Registry32
$UninstallRoot = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
$JavaRoots     = @('C:\Program Files (x86)\Java')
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
# Java versions look like "8u513" or "Java 8 Update 513"; both parse to 513.
# Returns an empty list when detected; reason strings otherwise. Never modifies the system.
# ============================================================================

function Get-JavaUpdateNumber {
    param([string]$Text)

    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $result = [regex]::Match($Text, '(?i)(?:8u|Update\s+)(\d+)')
    if (-not $result.Success) { return $null }
    return [int]$result.Groups[1].Value
}

function Test-DetectionState {
    $reasons  = [System.Collections.Generic.List[string]]::new()
    $detected = $false

    # --- Check 1: uninstall registry entries -------------------------------
    try {
        $registryBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
            [Microsoft.Win32.RegistryHive]::LocalMachine, $RegistryView)
        try {
            $uninstallRootKey = $registryBase.OpenSubKey($UninstallRoot)
            if ($null -eq $uninstallRootKey) {
                $reasons.Add("Uninstall root not found in ${RegistryView} view")
            }
            else {
                $matchedEntry = $false
                foreach ($subKeyName in $uninstallRootKey.GetSubKeyNames()) {
                    $entryKey = $uninstallRootKey.OpenSubKey($subKeyName)
                    if ($null -eq $entryKey) { continue }

                    $displayName    = [string]$entryKey.GetValue('DisplayName')
                    $displayVersion = [string]$entryKey.GetValue('DisplayVersion')
                    $entryKey.Dispose()

                    if ([string]::IsNullOrWhiteSpace($displayName)) { continue }
                    $update = Get-JavaUpdateNumber -Text $displayName
                    if ($null -eq $update) { $update = Get-JavaUpdateNumber -Text $displayVersion }
                    if ($null -eq $update) { continue }

                    $matchedEntry = $true
                    if ($update -ge $RequiredUpdate) {
                        Write-Log -Message "Registry (${RegistryView}) reports ${displayName} ${displayVersion}" -Level 'DEBUG'
                        $detected = $true
                    }
                    else {
                        $reasons.Add("Registry reports Java 8 update ${update}, older than required ${RequiredUpdate}")
                    }
                }
                if (-not $matchedEntry) {
                    $reasons.Add("No Java 8 Update entry found in ${RegistryView} uninstall registry")
                }
            }
        }
        finally {
            $uninstallRootKey.Dispose()
            $registryBase.Dispose()
        }
    }
    catch {
        $reasons.Add("Cannot read ${RegistryView} uninstall registry: $($_.Exception.Message)")
    }

    # --- Check 2: Java 8 folders -------------------------------------------
    foreach ($javaRoot in $JavaRoots) {
        if (-not (Test-Path -LiteralPath $javaRoot -PathType Container)) {
            $reasons.Add("Java root not present: ${javaRoot}")
            continue
        }

        try {
            $javaFolders = @(Get-ChildItem -LiteralPath $javaRoot -Directory -ErrorAction Stop)
        }
        catch {
            $reasons.Add("Cannot enumerate ${javaRoot}: $($_.Exception.Message)")
            continue
        }

        $matchedFolder = $false
        foreach ($folder in $javaFolders) {
            $versionMatch = [regex]::Match($folder.Name, '^(?:jre|jdk)1\.8\.0_(\d+)$')
            if (-not $versionMatch.Success) { continue }

            $matchedFolder = $true
            $update = [int]$versionMatch.Groups[1].Value
            $javaExecutable = Join-Path $folder.FullName 'bin\java.exe'
            if (-not (Test-Path -LiteralPath $javaExecutable -PathType Leaf)) {
                $reasons.Add("java.exe missing in $($folder.FullName)")
                continue
            }

            if ($update -ge $RequiredUpdate) {
                Write-Log -Message "Found Java 8 update ${update} in $($folder.FullName)" -Level 'DEBUG'
                $detected = $true
            }
            else {
                $reasons.Add("Java 8 update ${update} in $($folder.FullName) is older than required ${RequiredUpdate}")
            }
        }
        if (-not $matchedFolder) {
            $reasons.Add("No Java 8 folder found under ${javaRoot}")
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
    Write-Log -Message "Detection started - required Java 8 update ${RequiredUpdate}" -Level 'INFO'

    $reasons = Test-DetectionState

    if ($reasons.Count -eq 0) {
        Finish-Script -ExitCode 0 -Message "Detected - Java 8 update ${RequiredUpdate} or newer is installed" -Level 'SUCCESS'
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
