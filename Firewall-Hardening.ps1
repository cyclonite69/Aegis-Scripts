#requires -RunAsAdministrator
<#
 Script: Firewall-Hardening.ps1
  License: MIT
 Version: 1.1.0
 Purpose: Tighten Windows Defender Firewall without going full zero-trust.
          - Backs up current policy
          - Disables risky/unused inbound rules (consumer apps, OEM promos, mDNS, SMB on Public)
          - Blocks Edge Traversal on all rules
          - Leaves outbound policy as default Allow
#>

$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) { $ScriptRoot = "." }
. "$ScriptRoot\Utils.ps1"

Assert-Admin
Start-Log "Firewall-Hardening"

function Protect-AdminOnlyPath {
  param(
    [Parameter(Mandatory)][string]$LiteralPath,
    [switch]$Directory
  )
  $adminSid = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-32-544'
  $systemSid = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-18'
  $acl = Get-Acl -LiteralPath $LiteralPath
  $acl.SetAccessRuleProtection($true, $false)
  foreach ($rule in @($acl.Access)) {
    [void]$acl.RemoveAccessRule($rule)
  }
  $acl.SetOwner($adminSid)
  if ($Directory) {
    $inherit = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    $propagate = [System.Security.AccessControl.PropagationFlags]::None
    $allow = [System.Security.AccessControl.AccessControlType]::Allow
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
      $adminSid, 'FullControl', $inherit, $propagate, $allow)))
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
      $systemSid, 'FullControl', $inherit, $propagate, $allow)))
  } else {
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
      $adminSid, 'FullControl', 'Allow')))
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
      $systemSid, 'FullControl', 'Allow')))
  }
  Set-Acl -LiteralPath $LiteralPath -AclObject $acl
}

function Initialize-SecureBackupDirectory {
  param([Parameter(Mandatory)][string]$LiteralPath)
  if (Test-Path -LiteralPath $LiteralPath) {
    $item = Get-Item -LiteralPath $LiteralPath -Force
    if (-not $item.PSIsContainer) {
      throw "Refusing to use firewall backup path because it is not a directory: $LiteralPath"
    }
    if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
      throw "Refusing to use firewall backup path because it is a reparse point: $LiteralPath"
    }
  } else {
    New-Item -ItemType Directory -Force -Path $LiteralPath | Out-Null
  }
  Protect-AdminOnlyPath -LiteralPath $LiteralPath -Directory
}

function Protect-ExistingBackupItem {
  param([Parameter(Mandatory)][string]$LiteralPath)
  Get-ChildItem -LiteralPath $LiteralPath -Force | ForEach-Object {
    if ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
      throw "Refusing to use firewall backup path because it contains a reparse point: $($_.FullName)"
    }
    if ($_.PSIsContainer) {
      Protect-AdminOnlyPath -LiteralPath $_.FullName -Directory
      Protect-ExistingBackupItem -LiteralPath $_.FullName
    } else {
      Protect-AdminOnlyPath -LiteralPath $_.FullName
    }
  }
}

$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
if ([string]::IsNullOrWhiteSpace($env:ProgramData)) {
  throw 'ProgramData is not defined; cannot create a secure firewall backup directory.'
}
$aegisRoot = Join-Path $env:ProgramData 'Aegis'
$backupDir = Join-Path $aegisRoot 'Firewall_Backups'
Initialize-SecureBackupDirectory -LiteralPath $aegisRoot
Initialize-SecureBackupDirectory -LiteralPath $backupDir
Protect-ExistingBackupItem -LiteralPath $backupDir
$backupFile = Join-Path $backupDir ("FirewallBackup_{0}_{1}.wfw" -f $timestamp, [guid]::NewGuid().ToString('N'))
if (Test-Path -LiteralPath $backupFile) {
  throw "Refusing to export firewall policy because the backup path already exists: $backupFile"
}

Write-Step "Exporting current firewall policy to: $backupFile"
& netsh advfirewall export "$backupFile" | Out-Null
if ($LASTEXITCODE -ne 0) {
  throw "Firewall policy export failed with exit code $LASTEXITCODE."
}
if (-not (Test-Path -LiteralPath $backupFile -PathType Leaf)) {
  throw "Firewall policy export failed; backup file was not created: $backupFile"
}
$exportedBackup = Get-Item -LiteralPath $backupFile -Force
if ($exportedBackup.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
  throw "Refusing to use firewall backup because it is a reparse point: $backupFile"
}
if ($exportedBackup.Length -le 0) {
  throw "Firewall policy export failed; backup file is empty: $backupFile"
}
Protect-AdminOnlyPath -LiteralPath $backupFile

function Disable-RulesByDisplayName {
  param([string[]]$Names)
  foreach ($name in $Names) {
    # Try exact display name first
    $rules = Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue |
             Where-Object { $_.Direction -eq 'Inbound' -and $_.Enabled -eq 'True' }
    if (-not $rules) {
      # Fallback: case-insensitively match contains $name
      $rules = Get-NetFirewallRule -ErrorAction SilentlyContinue |
               Where-Object { $_.Direction -eq 'Inbound' -and $_.Enabled -eq 'True' -and $_.DisplayName -like "*$name*" }
    }
    if ($rules) {
      Write-Ok "Disabling inbound: $name ($($rules.Count))"
      $rules | Disable-NetFirewallRule | Out-Null
    }
  }
}

function Disable-RulesByGroupLike {
  param([string[]]$GroupPatterns)
  foreach ($pattern in $GroupPatterns) {
    $rules = Get-NetFirewallRule -ErrorAction SilentlyContinue |
      Where-Object { $_.Direction -eq 'Inbound' -and $_.Enabled -eq 'True' -and $_.Group -like $pattern }
    if ($rules) {
      Write-Ok "Disabling group like: $pattern ($($rules.Count))"
      $rules | Disable-NetFirewallRule | Out-Null
    }
  }
}

function Disable-RulesByLocalPort {
  param([string[]]$Ports)
  $all = Get-NetFirewallRule -ErrorAction SilentlyContinue |
         Where-Object { $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' }
  foreach ($r in $all) {
    $pf = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r -ErrorAction SilentlyContinue
    if ($pf -and $Ports -contains $pf.LocalPort) {
      Write-Ok ("Disabling inbound {0} (LocalPort {1})" -f $r.DisplayName, $pf.LocalPort)
      $r | Disable-NetFirewallRule | Out-Null
    }
  }
}

function Disable-FilePrinterSharingOnPublic {
  $fps = Get-NetFirewallRule -ErrorAction SilentlyContinue |
    Where-Object { $_.Enabled -eq 'True' -and $_.Group -like 'File and Printer Sharing*' -and $_.Profile.ToString().Contains('Public') }
  if ($fps) {
    Write-Ok "Disabling File & Printer Sharing on Public ($($fps.Count))"
    $fps | Disable-NetFirewallRule | Out-Null
  }
}

# 1) Block Edge Traversal wherever it's allowed
Write-Step "Blocking Edge Traversal..."
Get-NetFirewallRule -ErrorAction SilentlyContinue |
  Where-Object { $_.EdgeTraversalPolicy -eq 'Allow' } |
  Set-NetFirewallRule -EdgeTraversalPolicy Block

# 2) Quiet consumer/OEM inbound noise (keeps core Windows intact)
Disable-RulesByDisplayName @(
  'Microsoft Teams',
  'Microsoft Store',
  'Xbox',
  'Feedback Hub',
  'MSN Weather',
  'News',
  'Solitaire & Casual Games',
  'Microsoft Sticky Notes',
  'Microsoft To Do',
  'Windows Camera',
  'App Installer',
  'Windows Terminal',
  'GlassWire Service Inbound',
  'AcerSense',
  'Dropbox promotion',
  'Microsoft 365 (Office)'
)

# 3) Kill inbound mDNS discovery from browsers (UDP 5353)
Disable-RulesByDisplayName @('Google Chrome (mDNS-In)','Brave (mDNS-In)')

# 4) Disable weird dupes on TCP/UDP 7000
Disable-RulesByLocalPort @('7000')

# Also catch by group pattern if present
Disable-RulesByGroupLike @('{78E1CD88-49E3-476E-B926-580E596AD309}','Windows Feature Experience Pack')

# 5) Turn off File & Printer Sharing on Public
Disable-FilePrinterSharingOnPublic

Write-Step "Hardening complete."
Write-Ok "Backup: $backupFile"
Write-Ok "Rollback command: netsh advfirewall import `"$backupFile`""
Stop-Log

