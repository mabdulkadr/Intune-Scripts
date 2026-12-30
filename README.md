<div align="center">

# 🛡️ Intune Scripts

**Enterprise Intune automation — detection, remediation, and reporting for Microsoft Intune.**

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue?style=flat-square&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-lightgrey?style=flat-square)](#%EF%B8%8F-requirements)
[![CI](https://github.com/mabdulkadr/Intune-Scripts/actions/workflows/ci.yml/badge.svg)](https://github.com/mabdulkadr/Intune-Scripts/actions)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)

</div>

---

## 📋 Overview

A production-ready library of PowerShell 5.1 and macOS shell automation for Microsoft Intune and Microsoft Graph. It needs no Azure subscription.

The library brings the remediation catalogue into one clear structure. Every script runs in one of two ways: deployed by Intune (proactive remediations, custom compliance, shell script profiles), or run on its own from an admin workstation with interactive or app-only Microsoft Graph sign-in. All Azure Automation runbooks, Managed Identity branches, and deployment templates have been removed.

Every package uses a standard header, structured logging, and fixed exit codes, and each solution folder has its own README, so you can deploy each package on its own.

**Roadmap:** see [ROADMAP.md](ROADMAP.md) for the expansion plan (Secure Boot CA 2023, Autopilot, hardening).

---

## 📑 Contents

- [📋 Overview](#-overview)
- [✨ Features](#-features)
- [⚙️ Requirements](#%EF%B8%8F-requirements)
- [🚀 Installation](#-installation)
- [💻 Usage](#-usage)
- [📚 Index](#-index)
- [🛡️ Safety](#%EF%B8%8F-safety)
- [📊 Logging & Exit Codes](#-logging--exit-codes)
- [📜 Changelog](#-changelog)
- [🤝 Contributing](#-contributing)
- [👤 Author](#-author)
- [📄 License](#-license)
- [⚠️ Disclaimer](#%EF%B8%8F-disclaimer)

---

## ✨ Features

### Unified Intune automation library

* **Proactive remediations:** paired `detect-` / `remediate-` packages for cleanup, repair, hardening, and notifications
* **Custom compliance:** JSON discovery scripts for Intune custom compliance policies
* **Tenant and reporting tools:** backup and restore, assignment auditing, compliance and update reporting, and governance
* **Device operations:** bulk group management, Autopilot cleanup, sync, restart, wipe, and readiness reporting
* **Security tools:** BitLocker, LAPS (Local Administrator Password Solution), Defender, and Firewall posture checks and key rotation
* **macOS hygiene:** bash checks for FileVault, XProtect, Microsoft AutoUpdate (MAU), and privileged access

### Production focus

* **PowerShell 5.1 contract:** no aliases, typed exceptions, no empty catch blocks
* **Standard rich header** (`.SYNOPSIS` to `.NOTES`, with `.REMEDIATIONTYPE` / `.PAIRSCRIPT` on pairs and a real `.PERMISSIONS` field)
* **Standard logging block** (`Initialize-Log` / `Write-Banner` / `Write-Log` / `Finish-Script`) to `<SystemDrive>\IntuneLogs\<Solution>\` or `C:\ProgramData\<ScriptName>\Logs`
* **Exit-code contract:** detection `0` compliant / `1` non-compliant / `2` error; remediation `0` success / `1` failure / `2` error, with pre-check, fix, post-verify, and JSON output

### Azure-free, workstation-first

* No Azure Automation, no Managed Identity, no ARM (Azure Resource Manager) templates
* Graph tools support interactive sign-in (with the `Microsoft.Graph` / `MgGraphCommunity` fallback that avoids the Windows Web Account Manager, WAM) and app-only sign-in (`-TenantId` + `-ClientId` + `-ClientSecret` or `-CertificateThumbprint`)
* Scopes, URIs, and business logic are preserved from upstream; only the sign-in shell was unified

---

## ⚙️ Requirements

### Environment

* Windows PowerShell **5.1 or later** (PowerShell 7 is supported for workstation tools where noted)
* **Administrator privileges** on the admin workstation for Graph tools; **SYSTEM context** when deployed through Intune
* A Microsoft Intune tenant; no Azure subscription or Automation account is required
* macOS **10.15+** with `bash 3.2+` or `zsh` for the `Intune-macOS` checks

### Modules (workstation tools only)

```powershell
Install-Module Microsoft.Graph -Scope CurrentUser
```

Optional per script (declared in each header's `.PERMISSIONS`):

```powershell
Install-Module Microsoft.Graph.Authentication  # fallback handled automatically
```

Scripts deployed through Intune (remediations and compliance) need no Graph modules. They run in SYSTEM context with local logging only.

### Permissions

* Each script's header lists the exact Graph scopes or local privileges it needs (for example `DeviceManagementManagedDevices.Read.All`, `DeviceManagementConfiguration.Read.All`, `AuditLog.Read.All`, or local `SYSTEM`).
* For app-only runs, grant the declared **Application** permissions to the Entra app registration and admin-consent them.

---

## 🚀 Installation

Clone the repository, then deploy or run the package you need. Each solution folder is independent.

```powershell
git clone https://github.com/mabdulkadr/Intune-Scripts.git
cd Intune-Scripts
```

---

## 💻 Usage

### Workflow A — Deploy a remediation pair through Intune

For any folder under `Intune-Proactive-Remediations/` (for example `Disable-FastStartup`):

1. Open the package's own `README.md`; it is the deployment guide for that package.
2. In Intune: **Devices > Scripts and remediations > Create > Proactive remediations**.
3. Upload the **Detection script**: `detect-<Solution>.ps1`.
4. Upload the **Remediation script**: `remediate-<Solution>.ps1`.
5. Set **Run this script using the logged-on credentials**: **No** (SYSTEM), **Enforce script signature check**: **No**, **Run script in 64-bit PowerShell**: **Yes**.
6. Assign to a **staging device group**, set the schedule (for example hourly), test, then roll out to production.

> Detection `0` = compliant (no remediation), `1` = non-compliant (starts remediation), `2` = error (never treated as non-compliant). The remediation prints structured JSON and verifies its own result.

```powershell
# Optional local smoke test (read-only detection)
Set-ExecutionPolicy Bypass -Scope Process -Force
.\Intune-Proactive-Remediations\Disable-FastStartup\detect-Disable-FastStartup.ps1
$LASTEXITCODE  # 0 compliant, 1 non-compliant, 2 error
```

### Workflow B — Run a workstation tool (Graph, no Azure)

For tenant, reporting, and device tools (for example `Get-StaleDevices.ps1`, `Backup-IntuneConfiguration.ps1`):

**Mode 1 — Interactive sign-in (default):**

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
Install-Module Microsoft.Graph -Scope CurrentUser  # first time only

.\Intune-Device-Operations\Get-StaleDevices.ps1 -DaysInactive 90
.\Intune-Tenant-Tools\Backup-IntuneConfiguration.ps1 -OutputPath C:\Temp\IntuneBackup
```

On PowerShell 5.1, the tools fall back to `MgGraphCommunity` for sign-in without WAM when it is available; otherwise they use the standard `Connect-MgGraph` browser flow with the scopes declared in the script header.

**Mode 2 — App-only (unattended, with -TenantId):**

```powershell
# Client secret
.\Intune-Reporting-Tools\Get-DeviceComplianceReport.ps1 `
  -TenantId "11111111-1111-1111-1111-111111111111" `
  -ClientId "22222222-2222-2222-2222-222222222222" `
  -ClientSecret (Read-Host -AsSecureString "Client secret")

# Certificate thumbprint
.\Intune-Device-Operations\Get-StaleDevices.ps1 `
  -TenantId "11111111-1111-1111-1111-111111111111" `
  -ClientId "22222222-2222-2222-2222-222222222222" `
  -CertificateThumbprint "ABCDEF1234567890ABCDEF1234567890ABCDEF12"
```

App-only sign-in uses the `.default` scope and works on any machine where the certificate or secret is available, which suits scheduled tasks.

**macOS variant:**

```bash
chmod +x ./Intune-macOS/check-xprotect-status.sh
./Intune-macOS/check-xprotect-status.sh
shellcheck ./Intune-macOS/*.sh
```

---

## 📚 Index

### Project structure

```text
Intune-Scripts-main/
│
├── Intune-Proactive-Remediations/      73 pairs · 222 files (148 .ps1 + READMEs)  # +3 NEW (Repair-LowDiskSpace, Ensure-WindowsUpdateService, Repair-WindowsTimeSync); +8 in v2.1 (CA 2023, Lenovo, LLMNR, TeamsCache, Battery, LAPS drift, MultiSession, KB5124008)
│   └── <Solution>/  detect-<Solution>.ps1 · remediate-<Solution>.ps1 · README.md
│       NEW: SecureBoot-CA2023-Update · Enable-SecureBoot-Lenovo · Disable-LLMNR-NetBIOS · Clear-TeamsCache · Get-BatteryHealth · Test-WindowsLapsDrift · Enable-MultiSession · Repair-KB5124008SecureChannel · Repair-LowDiskSpace · Ensure-WindowsUpdateService · Repair-WindowsTimeSync
│
├── Intune-Custom-Compliance/           4 compliance packages · 13 files  # +2 NEW (BitLocker-EncryptionMethod, TrendMicro)
│   ├── Get-AppPresenceCompliance/
│   ├── Get-AppVersionCompliance/
│   ├── BitLocker-EncryptionMethod/     # NEW — XTS-AES 128/256 enforcement
│   ├── TrendMicro-Agent-Compliance/     # NEW — TrendMicro Apex One agent check
│
├── Intune-Security-Tools/              8 tools · 8 .ps1  # +1 NEW (Test-AsrRulesCoverage)
│   ├── Backup-BitLockerKeysToKeyVault.ps1
│   ├── Get-DefenderStatusReport.ps1
│   ├── Get-FirewallAsrStatus.ps1
│   ├── Get-IntuneBitLockerKeys.ps1          (from IntuneToolKit)
│   ├── Get-WindowsLapsAudit.ps1
│   ├── Rotate-BitLockerRecoveryKeys.ps1
│   ├── Rotate-MacOsFileVaultPasswords.ps1
│   └── Test-AsrRulesCoverage/          # NEW — ASR 18-rule GAP vs 25H2 baseline
│       └── Test-AsrRulesCoverage.ps1
│
├── Intune-Reporting-Tools/             37 reports (curated + adapted) + integrated dashboard suite · 37 .ps1 + READMEs  # +1 NEW (Hotpatch)
│   ├── Check-* / Get-* health & compliance suites (15 curated)
│   ├── Export-*/Find-*/Get-Entra*/Get-Intune* audit & inventory suites (31 from IntuneToolKit)
│   ├── Export-IntuneDashboard/           (integrated tenant dashboard — merged with former Get-DailyTenantReport in v2.0)
│   └── Get-HotpatchReadiness/          # NEW — Hotpatch eligibility (VBS/SKU/Build 26100+)
│       └── Get-HotpatchReadiness.ps1
│
├── Intune-Tenant-Tools/                7 standalone + 2 suites · 11 files
│   ├── Backup-IntuneConfiguration.ps1  · Restore-IntuneConfiguration.ps1
│   ├── Get-AssignmentFilterAudit.ps1   · Get-AssignmentMatrix.ps1  · Get-GroupAssignments.ps1
│   ├── Compare-PolicyDrift.ps1         · Get-IntuneRoleAssignments.ps1
│   ├── Approve-IntuneDriverUpdates/    (bulk driver approval suite)
│   └── Invoke-BulkRemediation/         (on-demand bulk remediation suite)
│
├── Intune-Device-Operations/           18 tools (15 isolated + 2 suites + 1 from IntuneToolKit) · 18 .ps1
│   ├── Get-StaleDevices.ps1  · Get-DevicesByScopeTag.ps1  · Get-Windows11Readiness.ps1  · Test-AutopilotReadiness.ps1
│   ├── Add-DevicesToGroupsFromCsv.ps1  · New-AppBasedGroups.ps1  · Rename-DevicesFromCsv.ps1
│   ├── Repair-PrimaryUserAssignment.ps1  · Sync-IntuneDevices.ps1  · Restart-IntuneDevices.ps1
│   ├── Remove-StaleAutopilotDevices.ps1  · Remove-DuplicateDeviceRecords.ps1  · Invoke-DeviceWipe.ps1
│   ├── Invoke-FullIntuneClientRepairEngine.ps1
│   ├── Set-DeliveryOptimization/        (suite)
│   └── Sync-AllIntuneDevices/          (suite)
│
├── Intune-Diagnostics/                 4 tools · 4 .ps1  # +1 NEW (Get-ImeDiagnostics)
│   ├── Collect-DeviceDiagnostics.ps1
│   ├── Get-DeviceCheckinHealth.ps1
│   ├── Get-EnrollmentFailureReport.ps1
│   └── Get-ImeDiagnostics/             # NEW — IME log timeline (Carbon Dark HTML)
│       └── Get-ImeDiagnostics.ps1
│
├── Intune-App-Tools/                   6 tools + 2 suites · 10 files
│   ├── Get-ApplicationInventory.ps1  · Get-AppInstallStatus.ps1  · Get-AppAssignmentConflicts.ps1
│   ├── Get-DuplicateApplications.ps1  · Get-VppLicenseReport.ps1  · Remove-OrphanedApps.ps1
│   └── Invoke-Win32AppAutoDeployer/             (Win32 app auto-deployer suite)
│
├── Intune-macOS/                       8 shell checks · 8 .sh (bash/zsh)  # +1 NEW (Platform SSO GA May 2026)
│   ├── check-applecare-warranty-status.sh
│   ├── check-available-msupdate-updates.sh
│   ├── check-msupdate-status.sh
│   ├── check-network-requirements.sh
│   ├── check-xprotect-status.sh
│   ├── check-platform-sso-status.sh    # NEW — Platform SSO GA
│   ├── last-reboot.sh
│   └── local-admins.sh
│
├── ROADMAP.md                          Expansion roadmap (Secure Boot CA 2023, Autopilot, hardening)
└── README.md                           This file (master index)
```

> **Taxonomy note:** The 8 core PowerShell categories above match the restructure plan; **Intune-macOS** is the 9th category (bash/zsh) that completes the cross-platform library. Counts reflect the current checkout and are updated as packages are added.

### Categories

| Category | Contents | Count | Docs |
| -------- | -------- | ----- | ---- |
| [Intune-Proactive-Remediations](Intune-Proactive-Remediations/README.md) | Paired detection/remediation packages (cleanup, repair, hardening, notifications, status) | **73 pairs** · 222 files *(+3 NEW: LowDiskSpace repair, WU service, Time sync; +8 in v2.1)* | [README](Intune-Proactive-Remediations/README.md) |
| [Intune-Custom-Compliance](Intune-Custom-Compliance/README.md) | Custom compliance discovery scripts emitting JSON (App Presence, App Version, BitLocker, TrendMicro) | **4 packages** · 13 files *(+2 NEW: BitLocker, TrendMicro)* | [README](Intune-Custom-Compliance/README.md) |
| [Intune-Security-Tools](Intune-Security-Tools/) | BitLocker / LAPS / Key Vault / Defender / Firewall & ASR posture and rotation | **8 tools** *(+1 NEW: ASR Coverage)* | [Folder](Intune-Security-Tools/) |
| [Intune-Reporting-Tools](Intune-Reporting-Tools/) | Tenant-wide reports: compliance, audit logs, Endpoint Analytics, Entra audits, device inventory/timeline, update rings & compliance, policy coverage | **37 tools** + integrated dashboard *(+1 NEW: Hotpatch Readiness)* | [Folder](Intune-Reporting-Tools/) |
| [Intune-Tenant-Tools](Intune-Tenant-Tools/) | Backup/restore, assignment & filter audits, drift comparison, RBAC, bulk remediation & driver approval | **9 tools** (7 + 2 suites) · 11 files | [Folder](Intune-Tenant-Tools/) |
| [Intune-Device-Operations](Intune-Device-Operations/) | Remote device actions & lifecycle: group bulk ops, Autopilot cleanup, sync/restart/wipe, readiness, DO, bulk actions (ToolKit) | **18 tools** (15 isolated + 2 suites + 1 from IntuneToolKit) | [Folder](Intune-Device-Operations/) |
| [Intune-Diagnostics](Intune-Diagnostics/) | Health checks & failure analysis: diagnostics collection, check-in health, enrollment failures | **4 tools** *(+1 NEW: IME Diagnostics)* | [Folder](Intune-Diagnostics/) |
| [Intune-App-Tools](Intune-App-Tools/) | App inventory, assignment conflicts, duplicates, orphan cleanup, VPP licensing, Win32 deployer | **7 tools** (6 + 1 suite) · 8 files | [Folder](Intune-App-Tools/) |
| [Intune-macOS](Intune-macOS/README.md) | macOS shell checks: warranty, MAU status/updates, network prerequisites, XProtect/SIP/Gatekeeper/FileVault, uptime, local admins | **8 scripts** · 8 .sh *(+1 NEW: Platform SSO GA)* | [README](Intune-macOS/README.md) |

---

## 🛡️ Safety

* Use each package's own `README.md` as the deployment guide. It documents exit codes, logging paths, and Intune assignment settings.
* Test every script in a **staging device group** before tenant-wide assignment.
* Detection errors exit with code `2`, so Intune never treats a crashed script as non-compliance; remediation verifies with pre-check, fix, post-verify, and structured JSON output.
* Destructive tools (`Invoke-DeviceWipe`, `Remove-StaleAutopilotDevices`, `Remove-DuplicateDeviceRecords`, `Remove-OrphanedApps`) are flagged in their READMEs; confirm the scope and back up before use.
* Apple Silicon vs Intel / Rosetta (macOS): all `Intune-macOS` checks use universal tools (`sysctl`, `dscl`, `sw_vers`, `nc`, `csrutil`, `spctl`, `fdesetup`) and run the same on both architectures; there is no Rosetta dependency. MAU checks call the native `msupdate` binary for the host architecture.
* No Azure dependencies remain. If a script still references Managed Identity or Automation variables, treat it as a bug and report it.

---

## 📊 Logging & Exit Codes

* Endpoint pairs log under `<SystemDrive>\IntuneLogs\<Solution>\`; workstation tools log under `C:\ProgramData\<ScriptName>\Logs` (see each script's header).
* **Detection:** `0` = compliant, `1` = non-compliant, `2` = error.
* **Remediation:** `0` = success, `1` = failure, `2` = error, with pre-check, fix, post-verify, and JSON output.

---

## 📜 Changelog

See [CHANGELOG.md](CHANGELOG.md) for the version history of this repository.

---

## 🤝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Please open an issue before large changes.

---

## 👤 Author

**Mohammad Abdelkader Omar**

GitHub: [@mabdulkadr](https://github.com/mabdulkadr)

Website: [momar.tech](https://momar.tech)

Tool page: [Intune Scripts on momar.tech](https://www.momar.tech/p/intune-scripts-tool.html)

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).

---

## ⚠️ Disclaimer

These scripts are provided "as is", without warranty of any kind. Test every script in a staging group before production use. The author accepts no liability for damage or data loss caused by their use.

---

<div align="center">

⭐ **If this tool saves you time, star the repo — it helps others find it.**

[Report an Issue](https://github.com/mabdulkadr/Intune-Scripts/issues) · [momar.tech](https://momar.tech)

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20A%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://www.buymeacoffee.com/mabdulkadrx)

</div>
