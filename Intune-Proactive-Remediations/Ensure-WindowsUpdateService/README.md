<div align="center">

# 🛡️ Ensure Windows Update Service

**Intune Proactive Remediation package that detects a stopped or disabled Windows Update service and repairs it.**

Detection checks the wuauserv service state and startup type; remediation sets the startup type to Manual (the Windows default) and starts the service, then verifies the result.

[![Intune](https://img.shields.io/badge/Intune-Proactive%20Remediation-10B981?style=for-the-badge)](#-intune-deployment)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0F172A?style=for-the-badge)](#%EF%B8%8F-requirements)
[![License](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](#-license)
[![Version](https://img.shields.io/badge/Version-1.0.0-334155?style=for-the-badge)](#-overview)

</div>

---

# 📖 Overview

**Ensure Windows Update Service** fixes a simple but common failure: the Windows Update service (wuauserv) stopped or set to Disabled, which silently blocks update scans and installations. The detection script reads the service state read-only; the remediation restores the Windows default (Manual startup) and starts the service.

Unlike a plain restart package, this one only acts when the service is stopped or disabled, and it repairs a Disabled startup type instead of only starting the service once.

---

# ✨ Core Features

### 🔹 Read-Only Detection
* Single CIM query of the wuauserv service state and start mode
* Never modifies the system during detection

### 🔹 Verified Remediation
* Pre-check, fix, and post-verify flow
* Sets a Disabled service back to Manual and starts it; a healthy service is left untouched

### 🔹 Enterprise Logging
* Written to `<SystemDrive>\IntuneLogs\Ensure-WindowsUpdateService\`

---

# 📂 Project Structure

```text
Ensure-WindowsUpdateService
│
├── detect-Ensure-WindowsUpdateService.ps1
├── remediate-Ensure-WindowsUpdateService.ps1
└── README.md
```

---

# 📜 Scripts Included

## 🔎 Detection Script

**File:** `detect-Ensure-WindowsUpdateService.ps1`

### Logic
Queries Win32_Service for wuauserv. Compliant means: state is Running and start mode is not Disabled.

### Exit Codes
* `0` = compliant
* `1` = non-compliant, or a detection error (log line is prefixed with ERROR)

## 🛠 Remediation Script

**File:** `remediate-Ensure-WindowsUpdateService.ps1`

### Exit Codes
* `0` = success (service running after the fix, or already healthy)
* `1` = failure, not elevated, or post-verify failed

---

# ⚙️ Requirements

### Operating System
* Windows 10 / Windows 11

### PowerShell
* Windows PowerShell 5.1

### Permissions
* Detection: no special rights (read-only)
* Remediation: Administrator / Intune SYSTEM context. The script never elevates itself; it checks at startup and exits with code 1 when not elevated.

### Logging
* `<SystemDrive>\IntuneLogs\Ensure-WindowsUpdateService\Ensure-WindowsUpdateService-Detection.txt`
* `<SystemDrive>\IntuneLogs\Ensure-WindowsUpdateService\Ensure-WindowsUpdateService-Remediation.txt`

---

# 🧭 Intune Deployment

1. In the Intune admin center, go to **Devices > Scripts and remediations**.
2. Create a script package and upload `detect-Ensure-WindowsUpdateService.ps1` as the detection script and `remediate-Ensure-WindowsUpdateService.ps1` as the remediation script.
3. Run the scripts in the SYSTEM context (the default for remediation packages).
4. Assign to a pilot device group first, review the logs, then expand.

---

# 🛡 Operational Notes

* Idempotent: safe to run repeatedly.
* If a Group Policy or update-management tool intentionally disables wuauserv in your environment, do not assign this package to those devices.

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
