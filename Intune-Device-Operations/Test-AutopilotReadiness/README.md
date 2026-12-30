<div align="center">

# 💻 Test-AutopilotReadiness

**Local, read-only readiness check that verifies whether a device meets the prerequisites for Windows Autopilot.**

Checks the Windows edition and build, TPM 2.0, Secure Boot, minimum RAM/CPU/disk, and connectivity to the well-known Autopilot endpoints, then reports a Pass/Fail table.

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0F172A?style=for-the-badge)](#%EF%B8%8F-requirements)
[![License](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](#-license)
[![Version](https://img.shields.io/badge/Version-1.0.0-334155?style=for-the-badge)](#-overview)

</div>

---

# 📖 Overview

**Test-AutopilotReadiness** answers one question before a device is handed to a user or reset for Autopilot: does this hardware and OS state actually support an Autopilot deployment? Run it on a reference device, a refurbished batch, or a machine that failed provisioning, and read the per-check table instead of guessing.

The script is strictly read-only and never elevates itself. Checks that cannot be read (for example Secure Boot state on legacy BIOS) report **Unknown**, and an Unknown counts as not ready.

---

# ✨ Features

* Windows edition check (Pro, Enterprise, or Education) and minimum build (default 19041)
* TPM presence and specification version 2.0 via WMI, plus Secure Boot state
* Minimum RAM (default 4 GB), processor cores (default 2), and system drive size (default 64 GB) — all configurable
* TCP 443 connectivity checks to login.microsoftonline.com, aadcdn.msauth.net, enterpriseregistration.windows.net, and ztd.dds.microsoft.com (skippable with `-SkipConnectivityCheck`)
* Results as a console table and as pipeline objects; log under `<SystemDrive>\IntuneLogs\Test-AutopilotReadiness\`

---

# 📂 Project Structure

```text
Test-AutopilotReadiness
│
├── Test-AutopilotReadiness.ps1
└── README.md
```

---

# 🚀 Usage

### Basic Usage

```powershell
.\Test-AutopilotReadiness.ps1
```

### With Parameters

```powershell
.\Test-AutopilotReadiness.ps1 -MinDiskGB 128 -SkipConnectivityCheck
```

# ⚙️ Parameters

| Parameter | Default | Description |
| --- | ---: | --- |
| `-MinBuild` | 19041 | Minimum Windows build number |
| `-MinRamGB` | 4 | Minimum installed RAM in GB |
| `-MinProcessorCores` | 2 | Minimum total processor cores |
| `-MinDiskGB` | 64 | Minimum total size of the system drive in GB |
| `-SkipConnectivityCheck` | off | Skips the endpoint connectivity checks |

### Exit Codes

* `0` = all checks passed (device is Autopilot-ready)
* `1` = one or more checks failed or unknown, or a script error

# ⚙️ Requirements

### Operating System
* Windows 10 / Windows 11

### PowerShell
* Windows PowerShell 5.1

### Permissions
* Standard user is enough for most checks; reading the TPM detail and Secure Boot state can require an elevated session on some devices. The script reports Unknown instead of failing when a value cannot be read.

---

# 🛡 Operational Notes

* This tool checks device readiness only. It does not register the hardware hash, assign a profile, or contact the Autopilot service.
* Connectivity checks test raw TCP 443 reachability; a proxy that requires authentication can still block the actual services even when TCP connects.

---

## 👤 Author
**Mohammad Abdelkader Omar**
GitHub: [@mabdulkadr](https://github.com/mabdulkadr)
Website: [momar.tech](https://momar.tech)

## 📜 License
This project is licensed under the [MIT License](https://opensource.org/licenses/MIT).

---

## ⚠ Disclaimer

These tools are provided as-is with no warranty of any kind. Test generated tools in a staging environment before deploying to production. The authors assume no liability for any damage or data loss resulting from their use.
