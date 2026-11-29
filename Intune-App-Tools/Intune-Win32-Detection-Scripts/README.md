<div align="center">

# Win32 App Detection Scripts

Custom detection scripts for Microsoft Intune Win32 applications.

Five read-only PowerShell 5.1 detectors that report `exit 0` (detected) or `exit 1` (not detected) for Google Chrome, 7-Zip, Notepad++, and Java 8 Update 513 on both architectures.

[![Scripts](https://img.shields.io/badge/Scripts-5%20Detectors-10B981?style=for-the-badge)](#-scripts-included)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](https://learn.microsoft.com/en-us/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0F172A?style=for-the-badge)](#-requirements)
[![Intune](https://img.shields.io/badge/Intune-Win32%20Detection-0F6CBD?style=for-the-badge)](#-typical-workflow)
[![License](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](#-license)
[![Version](https://img.shields.io/badge/Version-1.0.0-334155?style=for-the-badge)](#-overview)

[Overview](#-overview) • [Features](#-core-features) • [Scripts](#-scripts-included) • [Workflow](#-typical-workflow) • [License](#-license)

</div>

---

# Overview

This suite provides one self-contained detection script per Intune Win32 application. Each script runs as SYSTEM, reads only file and registry metadata, writes a structured log under `<SystemDrive>\IntuneLogs\`, and returns the Win32 detection exit code. No script modifies the device.

| Property | Value |
| -------- | ----- |
| Configuration | Apps > Windows > Windows apps (Win32) > Properties > Detection rules |
| Rules format | Use a custom detection script |
| Exit 0 | App detected (installed) |
| Exit 1 | App not detected (Intune installs the app) |
| PowerShell | Windows PowerShell 5.1 or later |
| Encoding | UTF-8 with BOM |

---

# Core Features

### Read-Only Detection
* Registry and file metadata only; no writes and no process launches.

### Self-Contained
* Canonical logging helpers are inlined in every script, so no companion files are needed beside the detector.

### Version Tolerance
* Notepad++ accepts a three-part `8.9.9` as `8.9.9.1`; Java parses both `8u513` and `Java 8 Update 513`.

### Architecture-Aware
* Dedicated x86 and x64 Java detectors open the matching registry view explicitly.

### Observable
* Console output plus a log file at `<SystemDrive>\IntuneLogs\<SolutionName>\<SolutionName>-Detection.txt`.

---

# Project Structure

```text
Intune-Win32-Detection-Scripts
│
├── GoogleChrome-Win32-Detection.ps1
├── 7Zip-Win32-Detection.ps1
├── NotepadPlusPlus-Win32-Detection.ps1
├── Java8-x86-Win32-Detection.ps1
├── Java8-x64-Win32-Detection.ps1
└── README.md
```

---

# Scripts Included

## GoogleChrome-Win32-Detection.ps1 (CLI)

**File**
```powershell
GoogleChrome-Win32-Detection.ps1
```

### Purpose / Logic / Exit Codes / Example

Checks both `chrome.exe` locations and compares `ProductVersion` with `158.0.8127.89`. The required version is set in `$RequiredVersion`.

| Code | Status |
| ---- | ------ |
| 0 | Chrome 158.0.8127.89 or newer is installed |
| 1 | Chrome is missing, older, or unreadable |

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\GoogleChrome-Win32-Detection.ps1
```

## 7Zip-Win32-Detection.ps1 (CLI)

**File**
```powershell
7Zip-Win32-Detection.ps1
```

### Purpose / Logic / Exit Codes / Example

Reads the 64-bit uninstall entry and `7z.exe` version, then compares with `26.06.00.0`. A two-part `26.06` is normalized to `26.06.00.0`.

| Code | Status |
| ---- | ------ |
| 0 | 7-Zip 26.06 x64 is installed |
| 1 | 7-Zip is missing, older, or unreadable |

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\7Zip-Win32-Detection.ps1
```

## NotepadPlusPlus-Win32-Detection.ps1 (CLI)

**File**
```powershell
NotepadPlusPlus-Win32-Detection.ps1
```

### Purpose / Logic / Exit Codes / Example

Reads both registry views and `notepad++.exe`, then compares with `8.9.9.1`. A three-part `8.9.9` is accepted as `8.9.9.1`.

| Code | Status |
| ---- | ------ |
| 0 | Notepad++ 8.9.9.1 x64 is installed |
| 1 | Notepad++ is missing, older, or unreadable |

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\NotepadPlusPlus-Win32-Detection.ps1
```

## Java8-x86-Win32-Detection.ps1 (CLI)

**File**
```powershell
Java8-x86-Win32-Detection.ps1
```

### Purpose / Logic / Exit Codes / Example

Enumerates the 32-bit (WOW6432Node) uninstall entries and the folders under `C:\Program Files (x86)\Java`, then compares the update number with `513`.

| Code | Status |
| ---- | ------ |
| 0 | Java 8 update 513 (x86) is installed |
| 1 | Java 8 x86 is missing, older, or unreadable |

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Java8-x86-Win32-Detection.ps1
```

## Java8-x64-Win32-Detection.ps1 (CLI)

**File**
```powershell
Java8-x64-Win32-Detection.ps1
```

### Purpose / Logic / Exit Codes / Example

Enumerates the 64-bit uninstall entries and the folders under `C:\Program Files\Java`, then compares the update number with `513`.

| Code | Status |
| ---- | ------ |
| 0 | Java 8 update 513 (x64) is installed |
| 1 | Java 8 x64 is missing, older, or unreadable |

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Java8-x64-Win32-Detection.ps1
```

---

# Typical Workflow

1. Open Microsoft Intune admin center > Apps > Windows > Windows apps (Win32).
2. Open the target app > Properties > Detection rules.
3. Set **Rules format** to **Use a custom detection script** and upload the matching script from this folder.
4. Leave **Run script as 32-bit process on 64-bit clients** set to **No**.
5. Review + save, then verify the app reports **Installed** on a client with the required version.

> Every script opens its registry view explicitly, so detection stays correct regardless of the 32-bit process setting.

---

# Requirements

### Operating System
* Windows 10 / Windows 11 clients; runs in the SYSTEM context.

### PowerShell
* Windows PowerShell **5.1 or later**.

### Permissions
* Local SYSTEM (Intune app detection). No elevation prompt and no Graph permissions.

---

# Operational Notes

* Detection scripts stay read-only; never add remediation logic to them.
* Keep **Enforce script signature check** off unless the scripts are code-signed.
* Detection runs on each Intune policy refresh; log files are appended and not rotated.
* To target a new app version, edit `$RequiredVersion` (or `$RequiredUpdate` for Java) in the relevant script.
* Validate with `Test-ToolCompliance.ps1 -ToolPath <file>` before deployment.

---

## Author

**Mohammad Abdelkader Omar**  
GitHub: [@mabdulkadr](https://github.com/mabdulkadr)  
Website: [momar.tech](https://momar.tech)

---

## License

This project is licensed under the [MIT License](https://opensource.org/licenses/MIT).

---

## Disclaimer

This skill and every script it generates are provided as-is with no warranty of any kind. Test generated tools in a staging environment before deploying to production. The authors assume no liability for any damage or data loss resulting from their use.

---

<div align="center">

⭐ **If this skill saves you time, star the repo — it helps others find it.**

[Report an Issue](../../issues) · [momar.tech](https://momar.tech)

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20A%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://www.buymeacoffee.com/mabdulkadrx)

Built with [**PowerShell Enterprise Admin**](https://github.com/mabdulkadr/powershell-enterprise-admin)

</div>
