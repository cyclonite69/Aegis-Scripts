#requires -RunAsAdministrator
<#
  Script: Remove-BloatWin11.ps1
  License: MIT
  Purpose: Safely remove common Windows 11 bloat (per-user + provisioned) and keep core OS intact.
  Params:
    -Aggressive         : also remove extra consumer features (Xbox services, Mixed Reality, People, etc.)
    -IncludeOneDrive    : also remove OneDrive (optional)
    -IncludeWidgets     : also remove Web Experience Pack (widgets/search content) [not recommended]
    -DryRun             : only show what would be removed
#>

param(
  [switch]$Aggressive,
  [switch]$IncludeOneDrive,
  [switch]$IncludeWidgets,
  [switch]$DryRun
)

# Load Utils
$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) { $ScriptRoot = "." }
. "$ScriptRoot\Utils.ps1"

Assert-Admin
Start-Log "Remove-BloatWin11"

# --- Restore point (best effort) ---
try {
  Write-Step "Creating restore point (Checkpoint-Computer)..."
  if (-not $DryRun) {
      Checkpoint-Computer -Description "PreDebloat_$(Get-Date -Format 'yyyyMMdd_HHmmss')" -RestorePointType "MODIFY_SETTINGS" -ErrorAction SilentlyContinue
      Write-Ok "Restore point created."
  } else {
      Write-DryRun "Create restore point"
  }
} catch { Write-Warn "Restore point skipped: $($_.Exception.Message)" }

# --- Define removal sets (DisplayName or wildcard) ---
# Core-safe consumer apps (default)
$RemovePatterns = @(
  'Microsoft.BingNews*',
  'Microsoft.BingWeather*',
  'Microsoft.GetHelp*',
  'Microsoft.Getstarted*',
  'Microsoft.Microsoft3DViewer*',
  'Microsoft.MicrosoftOfficeHub*',        # Office hub (not Office apps)
  'Microsoft.MicrosoftSolitaireCollection*',
  'Microsoft.MixedReality.Portal*',
  'Microsoft.MSPaint*Preview*',           # legacy previews
  'Microsoft.People*',
  'Microsoft.SkypeApp*',
  'Microsoft.Todos*',
  'Microsoft.WindowsAlarms*',
  'Microsoft.WindowsFeedbackHub*',
  'Microsoft.WindowsMaps*',
  'Microsoft.XboxApp*',
  'Microsoft.XboxGameOverlay*',
  'Microsoft.XboxGamingOverlay*',
  'Microsoft.XboxIdentityProvider*',
  'Microsoft.XboxSpeechToTextOverlay*',
  'Microsoft.ZuneMusic*',                 # Groove
  'Microsoft.ZuneVideo*'                  # Movies & TV
)

# Aggressive set (only if -Aggressive)
$AggressivePatterns = @(
  'Microsoft.549981C3F5F10*',             # Cortana remnants
  'Microsoft.YourPhone*',                 # Phone Link
  'Microsoft.WindowsCamera*',
  'Microsoft.MicrosoftStickyNotes*',
  'Microsoft.OneConnect*',                # Mobile plans/Connectivity
  'Clipchamp.Clipchamp*',
  'MicrosoftTeams*'                       # Personal Teams (not M365 Work/School classic MSI)
)

# Optional removals
if ($IncludeOneDrive)   { $Aggressive = $true }  # piggyback into aggressive section for service cleanup
if ($IncludeWidgets)    { $AggressivePatterns += 'MicrosoftWindows.Client.WebExperience*' } # Widgets/Search feed

# OEM samples (catch-and-kill if present)
$OEMPatterns = @(
  'Acer*','ASUS*','Baidu*','ByteDance*','CyberLink*','Dolby*',
  'HP*','Lenovo*','McAfee*','WildTangent*','XING*'
)

# --- Helper: remove per-user Appx + provisioned copies ---
function Remove-AppxEverywhere([string]$pattern){
  $foundUser = Get-AppxPackage -AllUsers | Where-Object { $_.Name -like $pattern }
  $foundProv = Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $pattern }

  if(-not $foundUser -and -not $foundProv){ return }

  foreach($p in $foundUser){
    if($DryRun){ Write-DryRun "Remove-AppxPackage $($p.Name) for user $($p.UserSid)" }
    else{
      try { 
          Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction SilentlyContinue 
          Write-Ok "Removed Appx: $($p.Name)"
      } catch {}
    }
  }
  foreach($q in $foundProv){
    if($DryRun){ Write-DryRun "Remove-AppxProvisionedPackage $($q.DisplayName)" }
    else{
      try { 
          Remove-AppxProvisionedPackage -Online -PackageName $q.PackageName -ErrorAction SilentlyContinue 
          Write-Ok "Removed Provisioned: $($q.DisplayName)"
      } catch {}
    }
  }
}

# --- Execute removals ---
Write-Step "Pass 1: common consumer apps"
$RemovePatterns | ForEach-Object { Remove-AppxEverywhere $_ }

if($Aggressive){
  Write-Step "Pass 2: aggressive set"
  $AggressivePatterns | ForEach-Object { Remove-AppxEverywhere $_ }
}

Write-Step "Pass 3: OEM cruft (if present) — using winget/Get-Package where available"
# Winget (best) — silently attempt, otherwise fall back to MSI/Programs
$winget = Get-Command winget -ErrorAction SilentlyContinue
foreach($pat in $OEMPatterns){
  if($winget){
    try{
      $ids = winget list --source winget | Select-String -Pattern $pat
      foreach($line in $ids){
        $parts = ($line -split '\s{2,}').Trim() | Where-Object {$_}
        # Expect: Name, Id, Version, Source (approx). Be defensive:
        $id = $parts | Select-Object -Skip 1 | Select-Object -First 1
        if($id){
          if($DryRun){ Write-DryRun "winget uninstall --id `"$id`" --silent" }
          else{ 
              winget uninstall --id "$id" --silent --accept-source-agreements --accept-package-agreements | Out-Null 
              Write-Ok "winget uninstall: $id"
          }
        }
      }
    } catch {}
  } else {
    # Fallback: Programs/MSI inventory
    try{
      $pkgs = Get-Package | Where-Object { $_.Name -like $pat }
      foreach($pkg in $pkgs){
        if($DryRun){ Write-DryRun "Uninstall-Package `"$($pkg.Name)`" -Force" }
        else{ 
            Uninstall-Package -Name $pkg.Name -Force -ErrorAction SilentlyContinue 
            Write-Ok "Uninstall-Package: $($pkg.Name)"
        }
      }
    } catch {}
  }
}

# --- Optional: OneDrive removal ---
if($IncludeOneDrive){
  Write-Step "Removing OneDrive (app + leftovers)"
  if($DryRun){
    Write-DryRun "oneDriveSetup.exe /uninstall + folder cleanup"
  } else {
    try{
      Stop-Process -Name OneDrive -ErrorAction SilentlyContinue
      $odsetup = "$env:SystemRoot\SysWOW64\OneDriveSetup.exe"
      if(-not (Test-Path $odsetup)){ $odsetup = "$env:SystemRoot\System32\OneDriveSetup.exe" }
      if(Test-Path $odsetup){ & $odsetup /uninstall | Out-Null }
      Start-Sleep -Seconds 2
      Remove-Item "$env:LOCALAPPDATA\Microsoft\OneDrive" -Recurse -Force -ErrorAction SilentlyContinue
      Remove-Item "$env:ProgramData\Microsoft OneDrive" -Recurse -Force -ErrorAction SilentlyContinue
      Remove-Item "$env:USERPROFILE\OneDrive" -Recurse -Force -ErrorAction SilentlyContinue
      Write-Ok "OneDrive removed."
    } catch {}
  }
}

# --- Final sanity: stop provisioned re-spawn of Xbox/News/Weather etc. ---
('Microsoft.Xbox','Microsoft.BingNews','Microsoft.BingWeather','Microsoft.WindowsMaps','Microsoft.GetHelp','Microsoft.Getstarted') |
  ForEach-Object { Remove-AppxEverywhere ($_.Trim() + '*') }

Write-Step "Done. A reboot is recommended."
Stop-Log
