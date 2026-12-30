<#
.SYNOPSIS
    Checks whether the local device meets the prerequisites for Windows Autopilot.

.DESCRIPTION
    Runs a local, read-only readiness check for Windows Autopilot deployment:
      - Windows edition (Pro, Enterprise, or Education) and build version
      - TPM present, ready, and specification version 2.0
      - Secure Boot state (UEFI)
      - Minimum RAM, processor cores, and system drive size
      - Basic TCP 443 connectivity to well-known Autopilot / Microsoft
        identity endpoints (login.microsoftonline.com,
        enterpriseregistration.windows.net, aadcdn.msauth.net,
        ztd.dds.microsoft.com)

    Results are written to the console as a Pass/Fail table, returned as
    objects for pipeline use, and logged. The script never changes anything
    on the device and never elevates itself. Some checks (TPM detail, Secure
    Boot state) return "Unknown" when the firmware interface cannot be read;
    an Unknown result counts as not ready.

    Exit contract:
      Exit 0 = all checks passed (device is Autopilot-ready)
      Exit 1 = one or more checks failed/unknown, or a script error

.PARAMETER MinBuild
    Minimum Windows build number. Default: 19041 (Windows 10 version 2004).

.PARAMETER MinRamGB
    Minimum installed RAM, in GB. Default: 4.

.PARAMETER MinProcessorCores
    Minimum total processor cores. Default: 2.

.PARAMETER MinDiskGB
    Minimum total size of the system drive, in GB. Default: 64.

.PARAMETER SkipConnectivityCheck
    Skips the endpoint connectivity checks (useful on isolated networks).

.EXAMPLE
    .\Test-AutopilotReadiness.ps1
    Runs all checks with the default minimums.

.EXAMPLE
    .\Test-AutopilotReadiness.ps1 -MinDiskGB 128 -SkipConnectivityCheck
    Requires a 128 GB system drive and skips the network checks.

.NOTES
    Author:  Mohammad Abdelkader Omar
    Version: 1.0.0
    Log file: <SystemDrive>\IntuneLogs\Test-AutopilotReadiness\Test-AutopilotReadiness.txt
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [int]$MinBuild = 19041,

    [Parameter(Mandatory = $false)]
    [int]$MinRamGB = 4,

    [Parameter(Mandatory = $false)]
    [int]$MinProcessorCores = 2,

    [Parameter(Mandatory = $false)]
    [int]$MinDiskGB = 64,

    [Parameter(Mandatory = $false)]
    [switch]$SkipConnectivityCheck
)

$ErrorActionPreference = 'Stop'

$ScriptName = 'Test-AutopilotReadiness'

# ---------------------------------------------------------------------------
# Logging: write to <SystemDrive>\IntuneLogs\<Script>; if the folder cannot
# be created, fall back to console output only (never fail because of logging).
# ---------------------------------------------------------------------------
$script:LogFile = $null
try {
    $logFolder = Join-Path -Path $env:SystemDrive -ChildPath "IntuneLogs\$ScriptName"
    if (-not (Test-Path -Path $logFolder)) {
        New-Item -Path $logFolder -ItemType Directory -Force | Out-Null
    }
    $script:LogFile = Join-Path -Path $logFolder -ChildPath "$ScriptName.txt"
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
    if ($script:LogFile) {
        try { Add-Content -Path $script:LogFile -Value $line -ErrorAction Stop } catch { Write-Verbose 'Log write failed; continuing without file logging.' }
    }
    Write-Verbose $line
}

$script:Results = New-Object System.Collections.ArrayList

function Add-CheckResult {
    param(
        [Parameter(Mandatory = $true)][string]$Check,
        [Parameter(Mandatory = $true)][ValidateSet('Pass', 'Fail', 'Unknown')][string]$Result,
        [Parameter(Mandatory = $true)][string]$Details
    )
    $row = [PSCustomObject]@{
        Check   = $Check
        Result  = $Result
        Details = $Details
    }
    [void]$script:Results.Add($row)
    Write-Log "$Check : $Result - $Details"
}

function Test-TcpEndpoint {
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [Parameter(Mandatory = $false)][int]$Port = 443,
        [Parameter(Mandatory = $false)][int]$TimeoutMs = 3000
    )
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($HostName, $Port, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $client.EndConnect($async)
            return $true
        }
        return $false
    }
    catch {
        Write-Verbose "TCP check to $HostName failed: $($_.Exception.Message)"
        return $false
    }
    finally {
        $client.Close()
    }
}

# ---------------------------------------------------------------------------
# Checks (all read-only)
# ---------------------------------------------------------------------------
try {
    Write-Log "Starting $ScriptName on $env:COMPUTERNAME."

    # --- Windows edition and build -----------------------------------------
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $build = [int]$os.BuildNumber
        if ($build -ge $MinBuild) {
            Add-CheckResult -Check 'Windows build' -Result 'Pass' -Details "$($os.Caption), build $build (minimum $MinBuild)"
        }
        else {
            Add-CheckResult -Check 'Windows build' -Result 'Fail' -Details "$($os.Caption), build $build is below the minimum $MinBuild"
        }

        $editionId = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name EditionID -ErrorAction Stop).EditionID
        if ($editionId -match 'Professional|Enterprise|Education') {
            Add-CheckResult -Check 'Windows edition' -Result 'Pass' -Details "EditionID: $editionId"
        }
        else {
            Add-CheckResult -Check 'Windows edition' -Result 'Fail' -Details "EditionID: $editionId (Autopilot requires Pro, Enterprise, or Education)"
        }

        # --- RAM ------------------------------------------------------------
        $ramGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        if ($ramGB -ge $MinRamGB) {
            Add-CheckResult -Check 'RAM' -Result 'Pass' -Details "$ramGB GB installed (minimum $MinRamGB GB)"
        }
        else {
            Add-CheckResult -Check 'RAM' -Result 'Fail' -Details "$ramGB GB installed is below the minimum $MinRamGB GB"
        }
    }
    catch {
        Add-CheckResult -Check 'Windows build' -Result 'Unknown' -Details "Could not read OS information: $($_.Exception.Message)"
        Add-CheckResult -Check 'Windows edition' -Result 'Unknown' -Details 'Could not read OS information.'
        Add-CheckResult -Check 'RAM' -Result 'Unknown' -Details 'Could not read OS information.'
    }

    # --- Processor cores -----------------------------------------------------
    try {
        $cores = (Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Measure-Object -Property NumberOfCores -Sum).Sum
        if ($cores -ge $MinProcessorCores) {
            Add-CheckResult -Check 'Processor cores' -Result 'Pass' -Details "$cores core(s) (minimum $MinProcessorCores)"
        }
        else {
            Add-CheckResult -Check 'Processor cores' -Result 'Fail' -Details "$cores core(s) is below the minimum $MinProcessorCores"
        }
    }
    catch {
        Add-CheckResult -Check 'Processor cores' -Result 'Unknown' -Details "Could not read processor information: $($_.Exception.Message)"
    }

    # --- System drive size ---------------------------------------------------
    try {
        $drive = [System.IO.DriveInfo]::new($env:SystemDrive.TrimEnd('\'))
        $sizeGB = [math]::Round($drive.TotalSize / 1GB, 1)
        if ($sizeGB -ge $MinDiskGB) {
            Add-CheckResult -Check 'System drive size' -Result 'Pass' -Details "$sizeGB GB total (minimum $MinDiskGB GB)"
        }
        else {
            Add-CheckResult -Check 'System drive size' -Result 'Fail' -Details "$sizeGB GB total is below the minimum $MinDiskGB GB"
        }
    }
    catch {
        Add-CheckResult -Check 'System drive size' -Result 'Unknown' -Details "Could not read the system drive: $($_.Exception.Message)"
    }

    # --- TPM 2.0 ---------------------------------------------------------------
    try {
        $tpm = Get-CimInstance -Namespace 'root\cimv2\security\microsofttpm' -ClassName Win32_Tpm -ErrorAction Stop
        if ($null -eq $tpm) {
            Add-CheckResult -Check 'TPM 2.0' -Result 'Fail' -Details 'No TPM device was reported by WMI.'
        }
        elseif (-not $tpm.IsEnabled_InitialValue -and -not $tpm.IsActivated_InitialValue) {
            Add-CheckResult -Check 'TPM 2.0' -Result 'Fail' -Details "TPM present (spec $($tpm.SpecVersion)) but not enabled/activated."
        }
        elseif ($tpm.SpecVersion -like '2.0*') {
            Add-CheckResult -Check 'TPM 2.0' -Result 'Pass' -Details "TPM spec version $($tpm.SpecVersion), enabled: $($tpm.IsEnabled_InitialValue)"
        }
        else {
            Add-CheckResult -Check 'TPM 2.0' -Result 'Fail' -Details "TPM spec version is $($tpm.SpecVersion); Autopilot attestation requires TPM 2.0."
        }
    }
    catch {
        Add-CheckResult -Check 'TPM 2.0' -Result 'Unknown' -Details "Could not query the TPM: $($_.Exception.Message)"
    }

    # --- Secure Boot -----------------------------------------------------------
    try {
        $secureBoot = Confirm-SecureBootUEFI -ErrorAction Stop
        if ($secureBoot) {
            Add-CheckResult -Check 'Secure Boot' -Result 'Pass' -Details 'Secure Boot is enabled.'
        }
        else {
            Add-CheckResult -Check 'Secure Boot' -Result 'Fail' -Details 'Secure Boot is disabled.'
        }
    }
    catch {
        Add-CheckResult -Check 'Secure Boot' -Result 'Unknown' -Details "Could not determine the Secure Boot state (BIOS/Legacy or access denied): $($_.Exception.Message)"
    }

    # --- Endpoint connectivity ---------------------------------------------------
    if (-not $SkipConnectivityCheck) {
        $endpoints = @(
            'login.microsoftonline.com',
            'aadcdn.msauth.net',
            'enterpriseregistration.windows.net',
            'ztd.dds.microsoft.com'
        )
        foreach ($endpoint in $endpoints) {
            if (Test-TcpEndpoint -HostName $endpoint -Port 443) {
                Add-CheckResult -Check "Connectivity $endpoint" -Result 'Pass' -Details 'TCP 443 reachable.'
            }
            else {
                Add-CheckResult -Check "Connectivity $endpoint" -Result 'Fail' -Details 'TCP 443 not reachable within 3 seconds.'
            }
        }
    }
    else {
        Write-Log 'Connectivity checks skipped by parameter.'
    }

    # --- Summary -------------------------------------------------------------------
    $script:Results | Format-Table -AutoSize | Out-String | Write-Output
    $failed = @($script:Results | Where-Object { $_.Result -ne 'Pass' })
    if ($failed.Count -eq 0) {
        Write-Log 'All checks passed. Device is Autopilot-ready.' -Level 'SUCCESS'
        $script:Results | Write-Output
        exit 0
    }
    else {
        Write-Log "$($failed.Count) check(s) did not pass. Device is not Autopilot-ready yet." -Level 'WARNING'
        $script:Results | Write-Output
        exit 1
    }
}
catch {
    Write-Log "Readiness check failed: $($_.Exception.Message)" -Level 'ERROR'
    exit 1
}
