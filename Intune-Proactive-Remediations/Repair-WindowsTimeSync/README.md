<div align="center">

# 🛡️ Repair Windows Time Sync

**Intune Proactive Remediation package that detects clock drift and a stopped Windows Time service, then forces a resync.**

Detection checks the W32Time service and the phase offset reported by w32tm; remediation starts the service when needed and runs `w32tm /resync`, then verifies the drift.

[![Intune](https://img.shields.io/badge/Intune-Proactive%20Remediation-10B981?style=for-the-badge)](#-intune-deployment)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0F172A?style=for-the-badge)](#%EF%B8%8F-requirements)
[![License](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](#-license)
[![Version](https://img.shields.io/badge/Version-1.0.0-334155?style=for-the-badge)](#-overview)

</div>

---

# 📖 Overview

**Repair Windows Time Sync** fixes clock drift, a silent cause of Kerberos failures, sign-in errors, and broken TLS validation. The detection script verifies that the Windows Time service (W32Time) is running and that the phase offset from `w32tm /query /status` is within the threshold (default 120 seconds). The remediation starts the service when needed, forces a resync against the already-configured time source, and verifies the result.

The existing NTP source configuration is never changed by this package.

---

# ✨ Core Features

### 🔹 Drift-Aware Detection
* Read-only; checks both the service state and the actual clock offset
* Falls back to a service-only check (with a logged warning) when the offset cannot be parsed

### 🔹 Verified Remediation
* Pre-check, fix, and post-verify flow
* Repairs a Disabled startup type, starts the service, runs `w32tm /resync /force`, then re-measures the drift

### 🔹 Enterprise Logging
* Written to `<SystemDrive>\IntuneLogs\Repair-WindowsTimeSync\`

---

# 📂 Project Structure

```text
Repair-WindowsTimeSync
│
├── detect-Repair-WindowsTimeSync.ps1
├── remediate-Repair-WindowsTimeSync.ps1
└── README.md
```

---

# 📜 Scripts Included

## 🔎 Detection Script

**File:** `detect-Repair-WindowsTimeSync.ps1`

### Parameters
* `-MaxDriftSeconds` — maximum allowed absolute drift in seconds (default 120)

### Exit Codes
* `0` = compliant (service running and drift within the threshold)
* `1` = non-compliant, or a detection error (log line is prefixed with ERROR)

## 🛠 Remediation Script

**File:** `remediate-Repair-WindowsTimeSync.ps1`

### Parameters
* `-MaxDriftSeconds` — threshold used by the post-verify check (default 120)

### Exit Codes
* `0` = success (service running and drift within the threshold after resync)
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
* `<SystemDrive>\IntuneLogs\Repair-WindowsTimeSync\Repair-WindowsTimeSync-Detection.txt`
* `<SystemDrive>\IntuneLogs\Repair-WindowsTimeSync\Repair-WindowsTimeSync-Remediation.txt`

---

# 🧭 Intune Deployment

1. In the Intune admin center, go to **Devices > Scripts and remediations**.
2. Create a script package and upload `detect-Repair-WindowsTimeSync.ps1` as the detection script and `remediate-Repair-WindowsTimeSync.ps1` as the remediation script.
3. Run the scripts in the SYSTEM context (the default for remediation packages).
4. Assign to a pilot device group first, review the logs, then expand.

---

# 🛡 Operational Notes

* Idempotent: a resync on a healthy clock is a no-op.
* A device whose time source itself is wrong (broken NTP hierarchy) will keep failing the post-verify; fix the source, not the endpoint.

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
