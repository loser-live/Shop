<#
  TechBench PowerShell Master Suite (Windows 10 / 11 - PowerShell 5.1+ Compatible)
  Run online: powershell -ep bypass -c "irm https://loser-live.github.io/Shop/shop.ps1 | iex"
  Or locally via Shop_Master_Local.bat
#>

$ErrorActionPreference = 'Continue'

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Require-AdminNotice([string]$TaskName) {
    if (-not (Test-IsAdmin)) {
        Write-Host ""
        Write-Host "[!] Administrator privileges are required for '$TaskName'." -ForegroundColor Red
        Write-Host "    Tip: Right-click PowerShell in the Start Menu -> Run as Administrator, then run again." -ForegroundColor Yellow
        return $false
    }
    return $true
}

function Pause-Shop {
    Write-Host ""
    Read-Host "Press Enter to return to the menu" | Out-Null
}

function Show-BatteryHealth {
    Write-Host "=== BATTERY HEALTH REPORT ===" -ForegroundColor Cyan
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($cs) { Write-Host ("Laptop Model : " + $cs.Manufacturer + " " + $cs.Model) -ForegroundColor White }
    $wb = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    if ($wb.Count -gt 0) {
        $chg = ($wb | ForEach-Object { [string]$_.EstimatedChargeRemaining + "%" }) -join ", "
        Write-Host ("Live Charge  : " + $chg)
    }

    $xmlPath = Join-Path $env:TEMP "shop_bat_rep.xml"
    Remove-Item $xmlPath -Force -ErrorAction SilentlyContinue
    $null = & powercfg /batteryreport /xml /output $xmlPath 2>&1

    $printed = $false
    if (Test-Path $xmlPath) {
        try {
            [xml]$doc = Get-Content -Path $xmlPath -Raw
            $bats = @($doc.BatteryReport.Batteries.Battery) | Where-Object { $_ -ne $null -and [double]$_.DesignCapacity -gt 0 }
            $i = 1
            foreach ($b in $bats) {
                $printed = $true
                $des = [double]$b.DesignCapacity
                $full = [double]$b.FullChargeCapacity
                $pct = [math]::Round(($full / $des) * 100, 1)
                $cyc = if ($b.CycleCount -and $b.CycleCount -ne "0") { $b.CycleCount } else { "N/A" }
                $st = if ($pct -ge 85) { "EXCELLENT" } elseif ($pct -ge 70) { "GOOD" } elseif ($pct -ge 50) { "WEAK" } else { "REPLACE SOON" }
                $col = if ($pct -ge 85) { "Green" } elseif ($pct -ge 70) { "Cyan" } elseif ($pct -ge 50) { "Yellow" } else { "Red" }
                Write-Host ("`nBattery #" + $i + " (" + $b.Manufacturer + " " + $b.Id + ")") -ForegroundColor Gray
                Write-Host ("  Design Capacity      : " + [math]::Round($des) + " mWh")
                Write-Host ("  Full Charge Capacity : " + [math]::Round($full) + " mWh")
                Write-Host ("  Cycle Count          : " + $cyc)
                Write-Host ("  Battery Health       : " + $pct + "%  [" + $st + "]") -ForegroundColor $col
                $i++
            }
        } catch {}
        Remove-Item $xmlPath -Force -ErrorAction SilentlyContinue
    }

    if (-not $printed) {
        try {
            $sd = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -ErrorAction Stop)
            $fc = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop)
            for ($i = 0; $i -lt $sd.Count; $i++) {
                $des = [double]$sd[$i].DesignedCapacity
                $full = if ($i -lt $fc.Count) { [double]$fc[$i].FullChargedCapacity } else { 0 }
                if ($des -gt 0 -and $full -gt 0) {
                    $printed = $true
                    $pct = [math]::Round(($full / $des) * 100, 1)
                    $col = if ($pct -ge 85) { "Green" } elseif ($pct -ge 70) { "Cyan" } elseif ($pct -ge 50) { "Yellow" } else { "Red" }
                    Write-Host ("`nBattery #" + ($i + 1) + " Health : " + $pct + "%  (" + [math]::Round($full) + " / " + [math]::Round($des) + " mWh)") -ForegroundColor $col
                }
            }
        } catch {}
    }

    if (-not $printed) {
        Write-Host "[!] No battery detected (Desktop PC or battery disconnected)." -ForegroundColor Yellow
    }
}

function Show-LaptopFullCheck {
    Write-Host "=== LAPTOP FULL CHECKUP REPORT ===" -ForegroundColor Cyan
    $report = New-Object System.Collections.Generic.List[string]
    function Add-Rep([string]$txt, [string]$col = "White") {
        Write-Host $txt -ForegroundColor $col
        $report.Add($txt)
    }

    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cpus = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)
    $rams = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)

    Add-Rep "--- [1] SYSTEM & WINDOWS ---" "Cyan"
    if ($cs) { Add-Rep ("Model      : " + $cs.Manufacturer + " " + $cs.Model) }
    if ($bios) { Add-Rep ("Serial No  : " + $bios.SerialNumber + " | BIOS: " + $bios.SMBIOSBIOSVersion) }
    if ($os) { Add-Rep ("Windows    : " + $os.Caption + " (" + $os.OSArchitecture + ", Build " + $os.BuildNumber + ")") }
    $lic = Get-CimInstance SoftwareLicensingProduct -ErrorAction SilentlyContinue | Where-Object { $_.ApplicationID -eq "55c92734-d682-4d71-983e-d6ec3f16059f" -and $_.PartialProductKey } | Select-Object -First 1
    if ($lic) {
        $ls = switch ($lic.LicenseStatus) { 1 { "ACTIVATED" } 0 { "NOT ACTIVATED" } 2 { "Grace" } 5 { "Notification" } default { "Status " + $lic.LicenseStatus } }
        $lc = if ($lic.LicenseStatus -eq 1) { "Green" } else { "Yellow" }
        Add-Rep ("License    : " + $ls + " (Key ends: " + $lic.PartialProductKey + ")") $lc
    } else { Add-Rep "License    : Not found" "Yellow" }

    Add-Rep "`n--- [2] CPU & RAM ---" "Cyan"
    foreach ($c in $cpus) {
        Add-Rep ("CPU        : " + $c.Name.Trim() + " (" + $c.NumberOfCores + "C/" + $c.NumberOfLogicalProcessors + "T)")
    }
    $totRam = if ($cs) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 2) } else { 0 }
    Add-Rep ("Total RAM  : " + $totRam + " GB (" + $rams.Count + " sticks)")
    foreach ($m in $rams) {
        $mt = switch ([int]$m.SMBIOSMemoryType) { 24 { "DDR3" } 26 { "DDR4" } 34 { "DDR5" } default { "RAM" } }
        $spd = if ($m.ConfiguredClockSpeed) { $m.ConfiguredClockSpeed } else { $m.Speed }
        Add-Rep ("  - " + $m.DeviceLocator + ": " + [math]::Round($m.Capacity / 1GB, 1) + " GB " + $mt + " @ " + $spd + " MHz")
    }

    Add-Rep "`n--- [3] STORAGE HEALTH ---" "Cyan"
    $pds = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    foreach ($pd in $pds) {
        $hc = if ($pd.HealthStatus -eq "Healthy") { "Green" } else { "Red" }
        Add-Rep ("  - " + $pd.FriendlyName + " | " + [math]::Round($pd.Size / 1GB, 1) + " GB | " + $pd.MediaType + "/" + $pd.BusType + " | " + $pd.HealthStatus) $hc
    }
    $vols = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq "Fixed" } | Sort-Object DriveLetter)
    foreach ($v in $vols) {
        Add-Rep ("    " + $v.DriveLetter + ": Free " + [math]::Round($v.SizeRemaining / 1GB, 1) + " GB / " + [math]::Round($v.Size / 1GB, 1) + " GB (" + $v.FileSystem + ")") "Gray"
    }

    Add-Rep "`n--- [4] GPU & DISPLAY ---" "Cyan"
    foreach ($g in $gpus) {
        $res = if ($g.CurrentHorizontalResolution) { [string]$g.CurrentHorizontalResolution + "x" + $g.CurrentVerticalResolution + " @ " + $g.CurrentRefreshRate + "Hz" } else { "Secondary" }
        Add-Rep ("  - " + $g.Name + " | " + $res)
    }

    Add-Rep "`n--- [5] WI-FI, BLUETOOTH, CAMERA ---" "Cyan"
    $nets = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch "Virtual|Hyper-V|Loopback|WAN Miniport" })
    foreach ($n in $nets) { Add-Rep ("  - Net: " + $n.Name + " (" + $n.InterfaceDescription + ") -> " + $n.Status) }
    $cam = @(Get-PnpDevice -Class Camera,Image -Status OK -ErrorAction SilentlyContinue)
    Add-Rep ("  - Camera    : " + $(if ($cam.Count -gt 0) { ($cam.FriendlyName -join ", ") } else { "Not detected" }))
    $bt = @(Get-PnpDevice -Class Bluetooth -Status OK -ErrorAction SilentlyContinue | Select-Object -First 1)
    Add-Rep ("  - Bluetooth : " + $(if ($bt.Count -gt 0) { "OK (" + $bt[0].FriendlyName + ")" } else { "Not detected" }))

    Write-Host ""
    Show-BatteryHealth

    Write-Host ""
    $sv = Read-Host "Save report as a TXT file on Desktop? [S = Save / Enter = Skip]"
    if ($sv -eq "S" -or $sv -eq "s") {
        $ts = Get-Date -Format "yyyyMMdd_HHmm"
        $dest = Join-Path ([Environment]::GetFolderPath("Desktop")) ("Laptop_Report_" + $ts + ".txt")
        $report | Set-Content -Path $dest -Encoding UTF8
        Write-Host ("Saved: " + $dest) -ForegroundColor Green
    }
}

function Invoke-DiskRepairNTFS {
    if (-not (Require-AdminNotice "Disk Repair & Format")) { return }
    Write-Host "=== DISK REPAIR & FULL NTFS FORMATTER (OS DISK PROTECTED) ===" -ForegroundColor Yellow

    $sysDrive = ($env:SystemDrive).TrimEnd(":")
    $sysDisks = @()
    try {
        $sp = Get-Partition -DriveLetter $sysDrive -ErrorAction SilentlyContinue
        if ($sp) { $sysDisks += $sp.DiskNumber }
    } catch {}

    $disks = @(Get-Disk | Sort-Object Number)
    foreach ($d in $disks) {
        $prot = ($d.IsBoot -or $d.IsSystem -or ($sysDisks -contains $d.Number))
        $gb = [math]::Round($d.Size / 1GB, 2)
        $tag = if ($prot) { "[PROTECTED - OS/WINDOWS]" } else { "[SAFE]" }
        $col = if ($prot) { "Red" } else { "Green" }
        Write-Host ("  Disk {0,-2} | {1,8} GB | {2,-6} | {3,-10} | {4} | {5}" -f $d.Number, $gb, $d.BusType, $d.OperationalStatus, $d.FriendlyName, $tag) -ForegroundColor $col
    }

    Write-Host ""
    $numStr = Read-Host "Enter Disk number (e.g. 1 or 2, or press Enter to cancel)"
    if ([string]::IsNullOrWhiteSpace($numStr)) { return }
    $n = -1
    if (-not [int]::TryParse($numStr, [ref]$n)) { Write-Host "[ERROR] Please enter a valid disk number." -ForegroundColor Red; return }

    $target = Get-Disk -Number $n -ErrorAction SilentlyContinue
    if (-not $target) { Write-Host ("[ERROR] Disk " + $n + " not found.") -ForegroundColor Red; return }
    if ($target.IsBoot -or $target.IsSystem -or ($sysDisks -contains $target.Number)) {
        Write-Host ("[BLOCKED] Disk " + $n + " is your OS/Windows disk! Format cancelled.") -ForegroundColor Red
        return
    }

    $gb = [math]::Round($target.Size / 1GB, 2)
    Write-Host ("Selected: Disk " + $n + " - " + $target.FriendlyName + " (" + $gb + " GB)") -ForegroundColor Cyan
    $conf = Read-Host "ALL DATA WILL BE ERASED! Type YES to confirm"
    if ($conf -cne "YES" -and $conf -ne "yes") { Write-Host "Cancelled."; return }

    if ($target.IsOffline) { Set-Disk -Number $n -IsOffline $false -ErrorAction SilentlyContinue }
    if ($target.IsReadOnly) { Set-Disk -Number $n -IsReadOnly $false -ErrorAction SilentlyContinue }

    $dpStyle = if ($target.Size -gt 2199023255552) { "gpt" } else { "mbr" }
    $psStyle = $dpStyle.ToUpper()

    $dpFile = Join-Path $env:TEMP "shop_ps_dp.txt"
    @(
        "select disk $n",
        "attributes disk clear readonly",
        "clean",
        "convert $dpStyle",
        "create partition primary",
        "format fs=ntfs quick override",
        "assign"
    ) | Set-Content -Path $dpFile -Encoding ASCII

    & diskpart /s $dpFile
    $rc = $LASTEXITCODE
    Remove-Item $dpFile -Force -ErrorAction SilentlyContinue

    if ($rc -ne 0) {
        Write-Host "[!] DiskPart error -> Running PowerShell force recovery..." -ForegroundColor Yellow
        try { Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false -ErrorAction Stop } catch {}
        Start-Sleep -Seconds 1
        try { Initialize-Disk -Number $n -PartitionStyle $psStyle -ErrorAction SilentlyContinue } catch {}
        $part = New-Partition -DiskNumber $n -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
        $null = Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel "Drive" -Confirm:$false -Force
    }

    Update-Disk -Number $n -ErrorAction SilentlyContinue
    $parts = Get-Partition -DiskNumber $n -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter }
    foreach ($p in $parts) {
        $v = Get-Volume -Partition $p -ErrorAction SilentlyContinue
        if ($v) {
            Write-Host ("Ready: " + $v.DriveLetter + ":\ | " + $v.FileSystem + " | Usable: " + [math]::Round($v.Size / 1GB, 2) + " GB") -ForegroundColor Green
        }
    }
}

function Invoke-WiFiRepair {
    if (-not (Require-AdminNotice "Wi-Fi & Network Repair")) { return }
    Write-Host "=== WI-FI & NETWORK REPAIR ===" -ForegroundColor Cyan
    Write-Host "1. Quick Fix (Winsock, IP, DNS, Proxy + Wi-Fi Adapter Restart - keeps saved passwords)"
    Write-Host "2. Deep Full Network Reset (netcfg -d - reboot required)"
    $c = Read-Host "Select Option [1 / 2]"
    if ($c -eq "1") {
        $null = & netsh winhttp reset proxy 2>&1
        $null = & ipconfig /release 2>&1
        $null = & ipconfig /flushdns 2>&1
        $null = & arp -d * 2>&1
        & netsh winsock reset
        & netsh int ip reset
        $null = & netsh int ipv6 reset 2>&1
        foreach ($svc in @("WlanSvc", "Dhcp", "Dnscache", "NlaSvc")) {
            $null = & sc.exe config $svc start= auto 2>&1
            Restart-Service -Name $svc -Force -ErrorAction SilentlyContinue
        }
        $wifi = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match "Wi-Fi|Wireless|WLAN|802\.11" -or $_.Name -match "Wi-Fi|WLAN" })
        foreach ($w in $wifi) {
            Write-Host ("Restarting: " + $w.Name) -ForegroundColor Cyan
            Enable-NetAdapter -Name $w.Name -Confirm:$false -ErrorAction SilentlyContinue
            Restart-NetAdapter -Name $w.Name -Confirm:$false -ErrorAction SilentlyContinue
        }
        $null = & pnputil /scan-devices 2>&1
        $null = & ipconfig /renew 2>&1
        Write-Host "[OK] Quick Wi-Fi Fix complete!" -ForegroundColor Green
    } elseif ($c -eq "2") {
        $ok = Read-Host "Deep reset will reinstall all network adapters. Type YES to confirm"
        if ($ok -eq "YES" -or $ok -eq "yes") {
            & netsh winsock reset
            & netsh int ip reset
            & netcfg -d
            Write-Host "[OK] Deep reset complete. Please restart the PC." -ForegroundColor Yellow
        }
    }
}

function Invoke-CpvToMp4 {
    Write-Host "=== CPV TO MP4 CONVERTER (NVR / VLC READY) ===" -ForegroundColor Cyan
    $ff = Get-Command ffmpeg -ErrorAction SilentlyContinue
    $ffExe = if ($ff) { $ff.Source } else { $null }
    if (-not $ffExe) {
        Write-Host "[!] FFmpeg is not installed on this system." -ForegroundColor Yellow
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            $ans = Read-Host "Install FFmpeg via winget? [Y/N]"
            if ($ans -eq "Y" -or $ans -eq "y") {
                & winget install -e --id Gyan.FFmpeg --accept-package-agreements --accept-source-agreements
                Write-Host "Please restart PowerShell after installation completes." -ForegroundColor Cyan
            }
        }
        return
    }

    $target = Read-Host "Enter folder or .cpv file path"
    if ([string]::IsNullOrWhiteSpace($target)) { return }
    $target = $target.Trim('"')
    if (-not (Test-Path $target)) { Write-Host "[ERROR] Path not found." -ForegroundColor Red; return }

    $files = if (Test-Path $target -PathType Container) {
        @(Get-ChildItem -Path $target -Filter "*.cpv" -Recurse -File)
    } else {
        @(Get-Item -Path $target)
    }

    if ($files.Count -eq 0) { Write-Host "No .cpv files found." -ForegroundColor Yellow; return }

    $okCount = 0; $failCount = 0
    foreach ($f in $files) {
        $out = [System.IO.Path]::ChangeExtension($f.FullName, ".mp4")
        Write-Host ("Converting: " + $f.Name) -ForegroundColor Cyan
        $done = $false
        foreach ($demux in @("", "dhav", "h264", "hevc")) {
            foreach ($aud in @($true, $false)) {
                Remove-Item $out -Force -ErrorAction SilentlyContinue
                $argsList = @("-y", "-hide_banner", "-loglevel", "error", "-stats")
                if ($demux -ne "") { $argsList += @("-f", $demux) }
                $argsList += @("-i", $f.FullName, "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p")
                if ($aud) { $argsList += @("-c:a", "aac", "-ar", "44100") } else { $argsList += @("-an") }
                $argsList += @("-movflags", "+faststart", $out)
                & $ffExe @argsList
                if ($LASTEXITCODE -eq 0 -and (Test-Path $out) -and ((Get-Item $out).Length -gt 1024)) {
                    $done = $true
                    break
                }
            }
            if ($done) { break }
        }
        if ($done) {
            Write-Host ("[OK] Saved: " + $out) -ForegroundColor Green
            $okCount++
        } else {
            Remove-Item $out -Force -ErrorAction SilentlyContinue
            Write-Host ("[FAIL] FFmpeg could not decode this .cpv header (use Smart Player / KVMS Pro -> Export to MP4): " + $f.Name) -ForegroundColor Red
            $failCount++
        }
    }
    Write-Host ("Done. Success: " + $okCount + ", Failed: " + $failCount) -ForegroundColor White
}

function Invoke-BlockUpdates {
    if (-not (Require-AdminNotice "Block Windows & Office Updates")) { return }
    Write-Host "=== BLOCK WINDOWS & MICROSOFT OFFICE / EXCEL UPDATES ===" -ForegroundColor Yellow
    $conf = Read-Host "Block Windows Update and Microsoft Office/365 updates & internet? Type YES to confirm"
    if ($conf -cne "YES" -and $conf -ne "yes") { Write-Host "Cancelled."; return }

    Write-Host "[1/6] Disabling Windows Update services..." -ForegroundColor Cyan
    foreach ($svc in @("wuauserv", "UsoSvc", "bits", "dosvc", "WaaSMedicSvc")) {
        $null = & net stop $svc /y 2>&1
        $null = & sc.exe config $svc start= disabled 2>&1
        $null = & reg add "HKLM\SYSTEM\CurrentControlSet\Services\$svc" /v Start /t REG_DWORD /d 4 /f 2>&1
    }

    Write-Host "[2/6] Applying Windows Update policy keys..." -ForegroundColor Cyan
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v DoNotConnectToWindowsUpdateInternetLocations /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v DisableWindowsUpdateAccess /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v SetDisableUXWUAccess /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v ExcludeWUDriversInQualityUpdate /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v AUOptions /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoRebootWithLoggedOnUsers /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" /v DODownloadMode /t REG_DWORD /d 100 /f 2>&1

    Write-Host "[3/6] Disabling Windows Update & Office scheduled tasks..." -ForegroundColor Cyan
    $tasks = @(
        "\Microsoft\Windows\WindowsUpdate\Scheduled Start",
        "\Microsoft\Windows\WindowsUpdate\sih",
        "\Microsoft\Windows\WindowsUpdate\sihboot",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task",
        "\Microsoft\Windows\UpdateOrchestrator\UpdateModelTask",
        "\Microsoft\Windows\UpdateOrchestrator\USO_UxBroker",
        "\Microsoft\Windows\UpdateOrchestrator\Report policies",
        "\Microsoft\Windows\WaaSMedic\PerformRemediation",
        "\Microsoft\Office\Office Automatic Updates 2.0",
        "\Microsoft\Office\Office Feature Updates",
        "\Microsoft\Office\Office Feature Updates Logon",
        "\Microsoft\Office\OfficeTelemetryAgentFallBack2016",
        "\Microsoft\Office\OfficeTelemetryAgentLogOn2016"
    )
    foreach ($t in $tasks) { $null = & schtasks /Change /TN $t /DISABLE 2>&1 }

    Write-Host "[4/6] Disabling Office / Excel updates..." -ForegroundColor Cyan
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v enableautomaticupdates /t REG_DWORD /d 0 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v hideupdatenotifications /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v hideenabledisableupdates /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v preventteamsinstall /t REG_DWORD /d 1 /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" /v UpdatesEnabled /t REG_SZ /d False /f 2>&1
    $null = & reg add "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Updates" /v UpdatesEnabled /t REG_SZ /d False /f 2>&1
    $null = & reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v disconnectedstate /t REG_DWORD /d 2 /f 2>&1
    $null = & reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v usercontentdisabled /t REG_DWORD /d 2 /f 2>&1
    $null = & reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v downloadcontentdisabled /t REG_DWORD /d 2 /f 2>&1

    Write-Host "[5/6] Adding Firewall outbound blocks..." -ForegroundColor Cyan
    $null = & netsh advfirewall set allprofiles state on 2>&1
    foreach ($rn in @("Block_WU_Service", "Block_WU_Exe", "Block_Office_Internet")) {
        $null = & netsh advfirewall firewall delete rule name="$rn" 2>&1
    }
    foreach ($s in @("wuauserv", "UsoSvc", "dosvc", "bits")) {
        $null = & netsh advfirewall firewall add rule name="Block_WU_Service" dir=out action=block service=$s enable=yes 2>&1
    }
    foreach ($exe in @("UsoClient.exe", "wuauclt.exe", "MusNotification.exe", "MusNotificationUx.exe", "WaaSMedicAgent.exe")) {
        $p = Join-Path "$env:SystemRoot\System32" $exe
        if (Test-Path $p) { $null = & netsh advfirewall firewall add rule name="Block_WU_Exe" dir=out action=block program="$p" enable=yes 2>&1 }
    }
    $offDirs = @(
        "$env:ProgramFiles\Microsoft Office\root\Office16",
        "${env:ProgramFiles(x86)}\Microsoft Office\root\Office16",
        "$env:ProgramFiles\Microsoft Office\Office16",
        "${env:ProgramFiles(x86)}\Microsoft Office\Office16",
        "$env:ProgramFiles\Common Files\microsoft shared\ClickToRun",
        "${env:ProgramFiles(x86)}\Common Files\microsoft shared\ClickToRun"
    )
    $offExes = @("EXCEL.EXE", "WINWORD.EXE", "POWERPNT.EXE", "OUTLOOK.EXE", "ONENOTE.EXE", "MSACCESS.EXE", "MSPUB.EXE", "OfficeC2RClient.exe", "OfficeClickToRun.exe", "sdxhelper.exe", "MsoSync.exe", "AppVShNotify.exe")
    foreach ($d in $offDirs) {
        if (-not $d) { continue }
        foreach ($f in $offExes) {
            $fp = Join-Path $d $f
            if (Test-Path $fp) { $null = & netsh advfirewall firewall add rule name="Block_Office_Internet" dir=out action=block program="$fp" enable=yes 2>&1 }
        }
    }

    Write-Host "[6/6] Done! Windows + Office/Excel updates & internet are blocked. Please RESTART once." -ForegroundColor Green
}

while ($true) {
    Clear-Host
    $adm = if (Test-IsAdmin) { "ADMIN MODE" } else { "USER MODE (Some tools need Admin)" }
    Write-Host "============================================================================" -ForegroundColor Cyan
    Write-Host ("                 TECHBENCH MASTER SUITE  [" + $adm + "]") -ForegroundColor White
    Write-Host "============================================================================" -ForegroundColor Cyan
    Write-Host "  1. Laptop Full Checkup (CPU, RAM, SSD, GPU, License, Battery)"
    Write-Host "  2. Battery Health % Check"
    Write-Host "  3. Hard Disk / Pendrive Repair & Full NTFS Format (OS Protected)"
    Write-Host "  4. Wi-Fi & Network Repair / Reset"
    Write-Host "  5. CPV to MP4 Converter (NVR / VLC Ready)"
    Write-Host "  6. Block Windows & Office / Excel Updates"
    Write-Host "  Q. Exit"
    Write-Host "----------------------------------------------------------------------------"
    $choice = Read-Host "Select Option"

    switch ($choice) {
        "1" { Show-LaptopFullCheck; Pause-Shop }
        "2" { Show-BatteryHealth; Pause-Shop }
        "3" { Invoke-DiskRepairNTFS; Pause-Shop }
        "4" { Invoke-WiFiRepair; Pause-Shop }
        "5" { Invoke-CpvToMp4; Pause-Shop }
        "6" { Invoke-BlockUpdates; Pause-Shop }
        "Q" { return }
        "q" { return }
        default { Write-Host "Invalid choice." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}
