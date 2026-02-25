# Contributing to Aegis Scripts

First off, thanks for taking the time to contribute! 🎉

We welcome contributions from the community to make Windows hardening safer, smarter, and more efficient.

## 🛠️ Development Setup

1.  **Fork the repository** on GitHub.
2.  **Clone your fork** locally.
3.  **Branch out** for your feature or fix (`git checkout -b feature/amazing-tweak`).

## 🧪 Testing Guidelines

**⚠️ CRITICAL:** These scripts modify system configurations.
*   **Always test in a Virtual Machine (VM)** before submitting a Pull Request.
*   Do not submit changes that have not been verified on a fresh Windows 11 installation.
*   Run the "Dry Run" modes (`-DryRun`) to ensure logging output is accurate.

## 📝 Coding Standards

*   **Language:** PowerShell 5.1+ (compatible with Core/7+ where possible).
*   **Style:**
    *   Use `PascalCase` for variables and functions.
    *   Use `Write-Step`, `Write-Ok`, `Write-Warn` from `Utils.ps1` for output. **Do not use `Write-Host` directly** in logic modules.
    *   Indent with **4 spaces**.
*   **Linting:** This repo uses **PSScriptAnalyzer**.
    *   Run `Invoke-ScriptAnalyzer -Path .` locally to check for issues before pushing.
    *   GitHub Actions will automatically run this on every PR.

## 📬 Submitting a Pull Request

1.  Push your changes to your fork.
2.  Open a Pull Request against the `main` branch.
3.  Describe your changes in detail.
    *   *What* does it fix/add?
    *   *Why* is it needed?
    *   *How* did you verify it?

## 🐛 Reporting Bugs

If you find a bug, please open an issue and include:
*   Your Windows Version (e.g., Win 11 23H2).
*   The script that failed.
*   The error message or log output.
