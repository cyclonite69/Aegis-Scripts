<#
  Script: Aegis-Controller.ps1
  License: MIT
  Purpose: GUI Dashboard to control Windows Hardening modules.
  Usage:   Run as Administrator.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) { $ScriptRoot = "." }

# --- Form Setup ---
$Form = New-Object System.Windows.Forms.Form
$Form.Text = "Aegis Hardening Controller"
$Form.Size = New-Object System.Drawing.Size(800, 600)
$Form.StartPosition = "CenterScreen"
$Form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
$Form.ForeColor = [System.Drawing.Color]::White

# --- Fonts ---
$FontTitle = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
$FontNormal = New-Object System.Drawing.Font("Segoe UI", 10)
$FontMono  = New-Object System.Drawing.Font("Consolas", 9)

# --- Header ---
$LblHeader = New-Object System.Windows.Forms.Label
$LblHeader.Text = "Windows Hardening Suite"
$LblHeader.Location = New-Object System.Drawing.Point(20, 20)
$LblHeader.Size = New-Object System.Drawing.Size(740, 30)
$LblHeader.Font = $FontTitle
$LblHeader.ForeColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$Form.Controls.Add($LblHeader)

# --- Selection Panel ---
$GrpModules = New-Object System.Windows.Forms.GroupBox
$GrpModules.Text = "Select Modules"
$GrpModules.Location = New-Object System.Drawing.Point(20, 60)
$GrpModules.Size = New-Object System.Drawing.Size(300, 230)
$GrpModules.ForeColor = [System.Drawing.Color]::LightGray
$GrpModules.Font = $FontNormal
$Form.Controls.Add($GrpModules)

$ChkBloat = New-Object System.Windows.Forms.CheckBox
$ChkBloat.Text = "Remove Bloatware"
$ChkBloat.Location = New-Object System.Drawing.Point(20, 30)
$ChkBloat.Size = New-Object System.Drawing.Size(250, 30)
$GrpModules.Controls.Add($ChkBloat)

$ChkFirewall = New-Object System.Windows.Forms.CheckBox
$ChkFirewall.Text = "Harden Firewall"
$ChkFirewall.Location = New-Object System.Drawing.Point(20, 65)
$ChkFirewall.Size = New-Object System.Drawing.Size(250, 30)
$GrpModules.Controls.Add($ChkFirewall)

$ChkServices = New-Object System.Windows.Forms.CheckBox
$ChkServices.Text = "Optimize Services"
$ChkServices.Location = New-Object System.Drawing.Point(20, 100)
$ChkServices.Size = New-Object System.Drawing.Size(250, 30)
$GrpModules.Controls.Add($ChkServices)

$ChkPrivacy = New-Object System.Windows.Forms.CheckBox
$ChkPrivacy.Text = "Privacy & Telemetry"
$ChkPrivacy.Location = New-Object System.Drawing.Point(20, 135)
$ChkPrivacy.Size = New-Object System.Drawing.Size(250, 30)
$GrpModules.Controls.Add($ChkPrivacy)

$ChkDiag = New-Object System.Windows.Forms.CheckBox
$ChkDiag.Text = "Run Network Diagnostics"
$ChkDiag.Location = New-Object System.Drawing.Point(20, 170)
$ChkDiag.Size = New-Object System.Drawing.Size(250, 30)
$GrpModules.Controls.Add($ChkDiag)

# --- Options Panel ---
$GrpOptions = New-Object System.Windows.Forms.GroupBox
$GrpOptions.Text = "Configuration"
$GrpOptions.Location = New-Object System.Drawing.Point(20, 300)
$GrpOptions.Size = New-Object System.Drawing.Size(300, 120)
$GrpOptions.ForeColor = [System.Drawing.Color]::LightGray
$GrpOptions.Font = $FontNormal
$Form.Controls.Add($GrpOptions)

$ChkDryRun = New-Object System.Windows.Forms.CheckBox
$ChkDryRun.Text = "Dry Run (Simulate only)"
$ChkDryRun.Location = New-Object System.Drawing.Point(20, 30)
$ChkDryRun.Size = New-Object System.Drawing.Size(250, 30)
$ChkDryRun.Checked = $true
$GrpOptions.Controls.Add($ChkDryRun)

$ChkAggressive = New-Object System.Windows.Forms.CheckBox
$ChkAggressive.Text = "Aggressive Mode (Bloatware)"
$ChkAggressive.Location = New-Object System.Drawing.Point(20, 65)
$ChkAggressive.Size = New-Object System.Drawing.Size(250, 30)
$GrpOptions.Controls.Add($ChkAggressive)

# --- Log Window ---
$TxtLog = New-Object System.Windows.Forms.RichTextBox
$TxtLog.Location = New-Object System.Drawing.Point(340, 60)
$TxtLog.Size = New-Object System.Drawing.Size(420, 360)
$TxtLog.Font = $FontMono
$TxtLog.BackColor = [System.Drawing.Color]::FromArgb(10, 10, 10)
$TxtLog.ForeColor = [System.Drawing.Color]::LimeGreen
$TxtLog.ReadOnly = $true
$TxtLog.ScrollBars = "Vertical"
$Form.Controls.Add($TxtLog)

# --- Action Buttons ---
$BtnRun = New-Object System.Windows.Forms.Button
$BtnRun.Text = "EXECUTE"
$BtnRun.Location = New-Object System.Drawing.Point(20, 440)
$BtnRun.Size = New-Object System.Drawing.Size(300, 50)
$BtnRun.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$BtnRun.ForeColor = [System.Drawing.Color]::White
$BtnRun.Font = $FontTitle
$BtnRun.FlatStyle = "Flat"
$Form.Controls.Add($BtnRun)

$BtnExit = New-Object System.Windows.Forms.Button
$BtnExit.Text = "Exit"
$BtnExit.Location = New-Object System.Drawing.Point(340, 440)
$BtnExit.Size = New-Object System.Drawing.Size(100, 50)
$BtnExit.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
$BtnExit.ForeColor = [System.Drawing.Color]::White
$BtnExit.Font = $FontNormal
$BtnExit.FlatStyle = "Flat"
$BtnExit.Add_Click({ $Form.Close() })
$Form.Controls.Add($BtnExit)

# --- Logic ---

function Log-ToGui($msg) {
    $TxtLog.AppendText("[$((Get-Date).ToString('HH:mm:ss'))] $msg`n")
    $TxtLog.ScrollToCaret()
    $Form.Refresh()
}

# Initial Banner
$TxtLog.AppendText("    ___    ___________ ___________ `n")
$TxtLog.AppendText("   /   |  / ____/ ___//  _/ ___/ `n")
$TxtLog.AppendText("  / /| | / __/  \__ \ / / \__ \  `n")
$TxtLog.AppendText(" / ___ |/ /___ ___/ // / ___/ /  `n")
$TxtLog.AppendText("/_/  |_/_____//____/___//____/   `n")
$TxtLog.AppendText("      WINDOWS HARDENING SUITE    `n")
$TxtLog.AppendText("---------------------------------`n")

$BtnRun.Add_Click({
    $BtnRun.Enabled = $false
    $BtnRun.Text = "Running..."
    $TxtLog.Clear()
    
    $jobs = @()
    $scripts = @()

    # Build list of scripts to run
    if ($ChkBloat.Checked) {
        $args = @()
        if ($ChkDryRun.Checked) { $args += "-DryRun" }
        if ($ChkAggressive.Checked) { $args += "-Aggressive" }
        $scripts += @{ Name="Remove-BloatWin.ps1"; Args=$args }
    }
    if ($ChkFirewall.Checked) {
        $scripts += @{ Name="Firewall-Hardening.ps1"; Args=@() }
    }
    if ($ChkServices.Checked) {
        $args = @()
        if ($ChkDryRun.Checked) { $args += "-DryRun" }
        $scripts += @{ Name="Disable-UnneededServices.ps1"; Args=$args }
    }
    if ($ChkPrivacy.Checked) {
        $scripts += @{ Name="Optimize-Privacy.ps1"; Args=@() }
    }
    if ($ChkDiag.Checked) {
        $scripts += @{ Name="Invoke-NetworkDiag.ps1"; Args=@() }
    }

    if ($scripts.Count -eq 0) {
        Log-ToGui "No modules selected."
        $BtnRun.Enabled = $true
        $BtnRun.Text = "EXECUTE"
        return
    }

    # Execute sequentially
    foreach ($item in $scripts) {
        $sName = $item.Name
        $sArgs = $item.Args
        $sPath = Join-Path $ScriptRoot $sName

        if (-not (Test-Path $sPath)) {
            Log-ToGui "Error: Script not found: $sName"
            continue
        }

        Log-ToGui "Starting: $sName $($sArgs -join ' ')"
        
        # We run via Start-Process to ensure it runs in a clean scope, 
        # but we wait and capture output via a temp file wrapper isn't easy with pure GUI.
        # Instead, we will use PowerShell Job to keep GUI responsive.
        
        Log-ToGui "Processing... (Please wait)"
        [System.Windows.Forms.Application]::DoEvents()

        try {
             $sName = $item.Name
             $sArgs = $item.Args
             
             # Create a job to run the script and redirect ALL streams (*>&1) to Success so Receive-Job catches them
             $job = Start-Job -ScriptBlock { 
                 param($RootPath, $ScriptName, $ScriptArgs)
                 Set-Location -Path $RootPath
                 # Execute and capture all output streams
                 & ".\$ScriptName" @ScriptArgs *>&1 
             } -ArgumentList $ScriptRoot, $sName, $sArgs

             while ($job.State -eq 'Running') {
                 # Poll for output
                 $results = Receive-Job -Job $job
                 if ($results) { 
                     foreach ($line in $results) { 
                         # Basic cleanup of objects vs strings
                         $msg = if ($line -is [string]) { $line } else { $line.ToString() }
                         $TxtLog.AppendText("  $msg`n") 
                     } 
                     $TxtLog.ScrollToCaret()
                 }
                 [System.Windows.Forms.Application]::DoEvents()
                 Start-Sleep -Milliseconds 100
             }
             
             # Final flush
             $results = Receive-Job -Job $job
             if ($results) { 
                 foreach ($line in $results) { 
                    $msg = if ($line -is [string]) { $line } else { $line.ToString() }
                    $TxtLog.AppendText("  $msg`n") 
                 } 
                 $TxtLog.ScrollToCaret()
             }
             Remove-Job -Job $job -Force
             
        } catch {
            Log-ToGui "Error running $sName : $($_.Exception.Message)"
        }
        
        Log-ToGui "Finished: $sName"
        Log-ToGui "------------------------------------------------"
    }

    Log-ToGui "All tasks completed."
    $BtnRun.Enabled = $true
    $BtnRun.Text = "EXECUTE"
})

# --- Show ---
$Form.Add_Shown({ $Form.Activate() })
[void]$Form.ShowDialog()
