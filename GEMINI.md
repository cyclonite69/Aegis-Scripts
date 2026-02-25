# Windows Hardening & Debloating Suite

This project is a collection of PowerShell scripts designed to optimize, harden, and diagnose Windows 11 systems. It focuses on privacy, security, and performance by removing bloatware, disabling unnecessary services, and tightening network configurations.

## Project Overview

- **Technologies:** PowerShell (5.1+), Windows Defender Firewall, Windows Task Scheduler, Registry manipulation.
- **Goal:** Provide a modular and repeatable way to "debloat" Windows 11 and apply security best practices (Hardening).
- **Key Features:**
    - Bloatware removal (Appx & Provisioned packages).
    - Firewall tightening (Inbound rule cleanup, Edge Traversal blocking).
    - Service optimization (Disabling telemetry and unneeded background services).
    - Privacy & Telemetry hardening (Registry-based policy enforcement).
    - DNS Hardening (DNS-over-HTTPS configuration, mDNS blocking).
    - Network diagnostics and automated logging.

## Core Scripts

| Script | Purpose |
| :--- | :--- |
| `Remove-BloatWin.ps1` | Removes per-user and provisioned Windows 11 bloatware. Supports aggressive mode and OEM cleanup. |
| `Firewall-Hardening.ps1` | Tightens inbound firewall rules, blocks Edge Traversal, and disables risky defaults like SMB on Public profiles. |
| `Disable-UnneededServices.ps1` | Disables or sets non-essential services (e.g., Telemetry, Print Spooler, Xbox) to Manual. |
| `Telemetry-NetDiag.ps1` | A comprehensive "all-in-one" script that applies registry-based privacy tweaks, DNS hardening, and sets up persistence via Scheduled Tasks. |
| `Net-Diag.ps1` | A diagnostic utility that collects network snapshots (ipconfig, netstat, etc.) and optional tshark captures into a zip file. |

## Usage Guidelines

### Prerequisites
- **Administrator Privileges:** All hardening scripts must be run as an Administrator.
- **Execution Policy:** You may need to bypass the execution policy:
  ```powershell
  Set-ExecutionPolicy Bypass -Scope Process
  ```

### Running Scripts
- **Debloating:**
  ```powershell
  .\Remove-BloatWin.ps1 -Aggressive -IncludeOneDrive -DryRun
  ```
- **Hardening:**
  ```powershell
  .\Firewall-Hardening.ps1
  .\Disable-UnneededServices.ps1 -DryRun
  ```
- **Telemetry & Persistence:**
  ```powershell
  .\Telemetry-NetDiag.ps1
  ```

## Development Conventions

- **Logging:** Most scripts use `Start-Transcript`. Logs are typically saved to `C:\Users\Public\Documents\`.
- **Safety First:**
    - Many scripts include a `-DryRun` switch.
    - `Firewall-Hardening.ps1` exports a `.wfw` backup before making changes.
    - `Remove-BloatWin.ps1` attempts to create a System Restore point.
- **Modularity:** Common tasks are wrapped in helper functions like `Ensure-RegistryValue`, `Step`, and `Ok` for consistent output.
- **Persistence:** `Telemetry-NetDiag.ps1` uses Scheduled Tasks (`TelemetryHarden-*`) to ensure settings are reapplied at startup, logon, and network connection.

## Key Files
- `firewall_rules.txt`: Likely a reference or export of rules.
- `GEMINI.md`: This instructional context file.
