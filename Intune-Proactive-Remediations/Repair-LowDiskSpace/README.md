<div align="center">

# 🛡️ Repair Low Disk Space

**Intune Proactive Remediation package that detects low free space on the system drive and safely cleans temporary locations.**

Detection compares the free space on the system drive with a configurable threshold; remediation cleans only %TEMP%, C:\Windows\Temp, and stale Windows Update download cache files — nothing else.

[![Intune](https://img.shields.io/badge/Intune-Proactive%20Remediation-10B981?style=for-the-badge)](#-intune-deployment)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0F172A?style=for-the-badge)](#%EF%B8%8F-requirements)
[![License](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](#-license)
[![Version](https://img.shields.io/badge/Version-1.0.0-334155?style=for-the-badge)](#-overview)

</div>

---

# 📖 Overview

**Repair Low Disk Space** keeps devices usable when the system drive fills up. The detection script measures the free space on the system drive and reports non-compliance when it drops below the threshold (default 10 GB). The remediation script then removes temporary files from three safe, well-known locations only and re-checks the free space.

Files locked by running processes are skipped, and the Windows Update cache is only cleaned for files older than the configured age (default 7 days).

---

# ✨ Core Features

### 🔹 Threshold-Based Detection
* Read-only; compares free space with `-ThresholdGB` (default 10)
* No changes are ever made by the detection script

### 🔹 Safe, Scoped Cleanup
* Cleans only %TEMP%, C:\Windows\Temp, and old files in C:\Windows\SoftwareDistribution\Download
* Locked or in-use files are skipped; nothing outside these locations is touched
* Pre-check, cleanup, and post-verify flow with a clear result in the log

### 🔹 Enterprise Logging
* Written to `<SystemDrive>\IntuneLogs\Repair-LowDiskSpace\`

---

# 📂 Project Structure

```text
Repair-LowDiskSpace
│
├── detect-Repair-LowDiskSpace.ps1
├── remediate-Repair-LowDiskSpace.ps1
└── README.md
```

---

# 📜 Scripts Included

## 🔎 Detection Script

**File:** `detect-Repair-LowDiskSpace.ps1`

### Logic
Reads the system drive free space with DriveInfo and compares it with `-ThresholdGB`.

### Exit Codes
* `0` = compliant (free space at or above the threshold)
* `1` = non-compliant, or a detection error (log line is prefixed with ERROR)

## 🛠 Remediation Script

**File:** `remediate-Repair-LowDiskSpace.ps1`

### Parameters
* `-ThresholdGB` — target free space in GB (default 10)
* `-MinFileAgeDays` — minimum age for Windows Update cache files (default 7)

### Exit Codes
* `0` = success (post-check at or above the threshold, or already healthy)
* `1` = failure, not elevated, or post-check still below the threshold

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
* `<SystemDrive>\IntuneLogs\Repair-LowDiskSpace\Repair-LowDiskSpace-Detection.txt`
* `<SystemDrive>\IntuneLogs\Repair-LowDiskSpace\Repair-LowDiskSpace-Remediation.txt`

---

# 🧭 Intune Deployment

1. In the Intune admin center, go to **Reports > Endpoint analytics > Proactive remediations** (or **Devices > Scripts and remediations**).
2. Create a script package and upload `detect-Repair-LowDiskSpace.ps1` as the detection script and `remediate-Repair-LowDiskSpace.ps1` as the remediation script.
3. Run the scripts in the SYSTEM context (this is the default for remediation packages).
4. Assign to a pilot device group first, review the logs, then expand.

---

# 🛡 Operational Notes

* Idempotent: repeated runs are safe; a second run simply finds less to clean.
* The cleanup is deliberately conservative. If the post-check still fails, the device needs manual review (large user data, WinSxS, or hibernation file are out of scope for this package).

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
