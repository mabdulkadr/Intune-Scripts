# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- Repository documentation standardised to the unified template (root README restructured with a Contents section and a full category Index; plain, simple English).
- Removed emoji characters from 36 script files (log and progress message text only; no logic changes). All files pass the PowerShell parser with zero errors.
- `Invoke-FullIntuneClientRepairEngine` no longer relaunches itself with `Start-Process -Verb RunAs`. It now checks for Administrator rights at startup, logs a clear message, and exits with code 1 when the session is not elevated (script version 2.1.1).
- Added explicit caution notes to the READMEs of the restart and shutdown remediation packages (`Restart-ComputerForced`, `Stop-ComputerImmediate`, `Restart-PendingReboot`, `Get-DeviceUptimeStatus`).

### Removed

- The inline TODO comment in `Export-IntuneDashboard.ps1` (the raw here-string report body). The refactor plan moved to the tool README under "Roadmap / Known Limitations"; no code changed.

## [2.1.0]

### Added

- Eight new proactive remediation packages: SecureBoot-CA2023-Update, Enable-SecureBoot-Lenovo, Disable-LLMNR-NetBIOS, Clear-TeamsCache, Get-BatteryHealth, Test-WindowsLapsDrift, Enable-MultiSession, Repair-KB5124008SecureChannel.
- New custom compliance packages: BitLocker-EncryptionMethod and TrendMicro-Agent-Compliance.
- Test-AsrRulesCoverage (security tools), Get-HotpatchReadiness (reporting), Get-ImeDiagnostics (diagnostics), and the Platform SSO check (macOS).

## [2.0.0]

### Changed

- The library was restructured into the current category taxonomy, and Export-IntuneDashboard was merged with the former Get-DailyTenantReport.
