#requires -RunAsAdministrator
<#
  Script: Invoke-NetworkDiag.ps1
  License: MIT
  Purpose: Collects network snapshots (ipconfig, netstat, etc.) and optional tshark captures.
           Bundles everything into a zip file.
#>

$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) { $ScriptRoot = "." }
. "$ScriptRoot\Utils.ps1"

Assert-Admin
Start-Log "Invoke-NetworkDiag"

$ts = Get-Date -Format yyyyMMdd_HHmmss
$diagRoot = Join-Path $Global:LogRoot "Net_Diag_$ts"
if (-not (Test-Path $diagRoot)) { New-Item -ItemType Directory -Force -Path $diagRoot | Out-Null }

function Run-CmdToFile($name, $cmd) {
    try { 
        Write-Step "Running: $cmd"
        cmd /c "$cmd" | Out-File -FilePath (Join-Path $diagRoot "$name.txt") -Encoding UTF8 
    } catch {
        Write-Warn "Failed: $cmd"
    }
}

# --- Collection ---
Run-CmdToFile 'ipconfig_all'      'ipconfig /all'
Run-CmdToFile 'route_print'       'route print'
Run-CmdToFile 'arp_a'             'arp -a'
Run-CmdToFile 'wlan_interfaces'   'netsh wlan show interfaces'
Run-CmdToFile 'wlan_networks'     'netsh wlan show networks mode=bssid'
Run-CmdToFile 'netstat_abno'      'netstat -abno'
Run-CmdToFile 'dns_1dot1dot1dot1' 'nslookup -type=a one.one.one.one 1.1.1.1'
Run-CmdToFile 'dns_google'        'nslookup -type=a google.com 8.8.8.8'
Run-CmdToFile 'tracert_1111'      'tracert -d 1.1.1.1'
Run-CmdToFile 'tracert_8888'      'tracert -d 8.8.8.8'

# Optional short capture if tshark exists
$tshark = "${env:ProgramFiles}\Wireshark	shark.exe"
if (Test-Path $tshark) {
    $pcap = Join-Path $diagRoot "diag_$ts.pcapng"
    try { 
        Write-Step "Starting 20s packet capture (tshark)..."
        Start-Process -FilePath $tshark -ArgumentList "-i Wi-Fi -a duration:20 -b filesize:25 -w `"$pcap`"" -WindowStyle Hidden -Wait
        Write-Ok "Capture saved: $pcap"
    } catch {
        Write-Warn "Capture failed."
    }
}

# Zip it up
$zipPath = Join-Path $env:USERPROFILE "Downloads\Net_Diag_$ts.zip"
$zipCreated = $false
try {
    Write-Step "Zipping results to $zipPath..."
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($diagRoot, $zipPath)
    $zipCreated = $true
    Write-Ok "Diag complete. Zip file created."
} catch {
    Write-Warn "Failed to zip results: $($_.Exception.Message)"
}

if ($zipCreated) {
    try {
        Remove-Item -LiteralPath $diagRoot -Recurse -Force
        Write-Ok "Removed uncompressed diagnostic files."
    } catch {
        Write-Warn "Failed to remove uncompressed diagnostic files: $($_.Exception.Message)"
    }
}

Stop-Log
