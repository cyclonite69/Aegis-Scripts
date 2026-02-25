#requires -RunAsAdministrator
<#
  Script: Optimize-Privacy.ps1
  License: MIT
  Purpose: Applies Windows 11 Privacy/Telemetry hardening, DNS security, and Performance tweaks.
           (Refactored from Telemetry-NetDiag.ps1)
#>

$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) { $ScriptRoot = "." }
. "$ScriptRoot\Utils.ps1"

Assert-Admin
Start-Log "Optimize-Privacy"

# =========================
# 1) Telemetry / Privacy
# =========================
Write-Step "Applying Telemetry & Privacy policies..."

Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' DWord 0
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' DWord 1
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' DWord 0
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' DWord 1
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' DWord 1
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerFeatures' DWord 1
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'         'TailoredExperiencesWithDiagnosticDataEnabled' DWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled'                                     DWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' DWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Siuf\Rules' 'PeriodInNanoSeconds'  QWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack' 'ShowedToastAtLevel' DWord 1

foreach($n in 'ContentDeliveryAllowed','FeatureManagementEnabled','OemPreInstalledAppsEnabled','PreInstalledAppsEnabled','PreInstalledAppsEverEnabled','SilentInstalledAppsEnabled','SoftLandingEnabled','SubscribedContent-338387Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled','SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-353698Enabled'){
  try { Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n DWord 0 } catch {}
}

# Tasks
foreach($t in @(
  '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
  '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
  '\Microsoft\Windows\Autochk\Proxy',
  '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
  '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask',
  '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
  '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
  '\Microsoft\Windows\Feedback\Siuf\DmClient',
  '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
  '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
  '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem',
  '\Microsoft\Windows\Shell\FamilySafetyMonitor'
)){ 
    try { 
        schtasks /change /tn $t /disable 2>$null | Out-Null
        Write-Ok "Task disabled: $t"
    } catch {}
}

# =========================
# 2) DNS hardening
# =========================
Write-Step "Hardening DNS settings..."
$dnsv4 = @('1.1.1.1','1.0.0.1')
$dnsv6 = @('2606:4700:4700::1111','2606:4700:4700::1001')
$servers = $dnsv4 + $dnsv6

Get-NetAdapter -Physical | Where-Object Status -eq Up | ForEach-Object {
  try { 
      Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses $servers -ErrorAction Stop 
      Write-Ok "DNS set for adapter: $($_.Name)"
  } catch {}
}

# DNS-over-HTTPS (DoH) - Windows 11 only
try {
    if ((Get-ComputerInfo).OsName -like '*Windows 11*') {
        $cfTemplate = 'https://cloudflare-dns.com/dns-query'
        foreach($ip in $servers){
            try {
            Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $cfTemplate -AutoUpgrade $true -AllowFallbackToUdp $false -ErrorAction SilentlyContinue
            Set-DnsClientDohServerAddress  -ServerAddress $ip -AutoUpgrade $true -AllowFallbackToUdp $false -ErrorAction SilentlyContinue
            } catch {}
        }
        Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DNSClient' 'EnableAutoDoh' DWord 2
        Write-Ok "DoH configured (Cloudflare)"
    }
} catch {}

# Disable NetBIOS / Multicast
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMultihomedNameResolution' DWord 0
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' DWord 0
Ensure-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\Internet Settings' 'DisableWpad' DWord 1

try { 
    Get-WmiObject Win32_NetworkAdapterConfiguration -Filter "IPEnabled=TRUE" | ForEach-Object { 
        try { $_.SetTcpipNetbios(2) | Out-Null } catch {} 
    } 
    Write-Ok "NetBIOS disabled on adapters"
} catch {}

Ensure-FirewallBlock -Name "Block mDNS outbound" -Direction Outbound -Protocol UDP -Port 5353
Ensure-FirewallBlock -Name "Block mDNS inbound"  -Direction Inbound  -Protocol UDP -Port 5353

# =========================
# 3) Performance / QoL
# =========================
Write-Step "Applying Performance / QoL tweaks..."
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '01'  DWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '256' DWord 0
Ensure-RegistryValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '04'  DWord 1
Ensure-RegistryValue 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' DWord 1

try { 
    Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue 
    Write-Ok "Memory Compression enabled"
} catch {}

Ensure-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' DWord 2 # Hardware Scheduling

# High Performance Power Plan
try { 
    powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null 
    Write-Ok "Ultimate Performance power plan added"
} catch {}

Write-Step "Privacy & Optimization complete."
Stop-Log
