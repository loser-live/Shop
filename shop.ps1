<#
  Shop Master Toolkit (Windows 10 / 11 - PowerShell 5.1+ Compatible)
  Run online: powershell -ep bypass -c "irm <YOUR_URL>/shop.ps1 | iex"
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
        Write-Host "[!] '$TaskName' ke liye Administrator permission zaroori hai." -ForegroundColor Red
        Write-Host "    Tip: Start menu -> 'PowerShell' par Right-click -> 'Run as Administrator' kholein aur dubara chalayein." -ForegroundColor Yellow
        return $false
    }
    return $true
}

function Pause-Shop {
    Write-Host ""
    Read-Host "Menu par wapas jaane ke liye Enter dabayein" | Out-Null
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
        Write-Host "[!] Koi battery detect nahi hui (Desktop PC ya battery disconnected)." -ForegroundColor Yellow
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
    $sv = Read-Host "Report Desktop par TXT file mein save karein? [S = Save / Enter = Skip]"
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
    $numStr = Read-Host "Disk number daalein (e.g. 1 ya 2, Cancel ke liye Enter)"
    if ([string]::IsNullOrWhiteSpace($numStr)) { return }
    $n = -1
    if (-not [int]::TryParse($numStr, [ref]$n)) { Write-Host "[ERROR] Valid number daalein." -ForegroundColor Red; return }

    $target = Get-Disk -Number $n -ErrorAction SilentlyContinue
    if (-not $target) { Write-Host ("[ERROR] Disk " + $n + " nahi mili.") -ForegroundColor Red; return }
    if ($target.IsBoot -or $target.IsSystem -or ($sysDisks -contains $target.Number)) {
        Write-Host ("[BLOCKED] Disk " + $n + " aapki OS/Windows disk hai! Format cancelled.") -ForegroundColor Red
        return
    }

    $gb = [math]::Round($target.Size / 1GB, 2)
    Write-Host ("Selected: Disk " + $n + " - " + $target.FriendlyName + " (" + $gb + " GB)") -ForegroundColor Cyan
    $conf = Read-Host "SARA DATA DELETE hoga! Confirm karne ke liye YES likhein"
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
        Write-Host "[!] DiskPart error -> PowerShell force recovery running..." -ForegroundColor Yellow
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
    Write-Host "1. Quick Fix (Winsock, IP, DNS, Proxy + Wi-Fi Adapter Restart - passwords SAFE)"
    Write-Host "2. Deep Full Network Reset (netcfg -d + Reboot required)"
    $c = Read-Host "Option [1 / 2]"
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
        $ok = Read-Host "Deep reset saare network adapters reinstall karega. YES likhein"
        if ($ok -eq "YES" -or $ok -eq "yes") {
            & netsh winsock reset
            & netsh int ip reset
            & netcfg -d
            Write-Host "[OK] Deep reset complete. PC Restart zaroori hai." -ForegroundColor Yellow
        }
    }
}

function Show-DiskSmartHealth {
    Write-Host "=== DISK SMART & HEALTH CHECK (READ-ONLY) ===" -ForegroundColor Cyan
    $pds = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    if ($pds.Count -eq 0) { Write-Host "No physical disks found via Storage API." -ForegroundColor Yellow; return }
    foreach ($pd in $pds) {
        $hc = if ($pd.HealthStatus -eq "Healthy") { "Green" } else { "Red" }
        Write-Host ("`nDrive : " + $pd.FriendlyName + " (" + [math]::Round($pd.Size / 1GB, 1) + " GB, " + $pd.MediaType + "/" + $pd.BusType + ")") -ForegroundColor White
        Write-Host ("  HealthStatus      : " + $pd.HealthStatus + " (" + $pd.OperationalStatus + ")") -ForegroundColor $hc
        try {
            $rel = $pd | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
            if ($rel) {
                if ($null -ne $rel.Temperature) { Write-Host ("  Temperature       : " + $rel.Temperature + " C") }
                if ($null -ne $rel.Wear) { Write-Host ("  SSD Wear Used     : " + $rel.Wear + "%") }
                if ($null -ne $rel.PowerOnHours) { Write-Host ("  Power-On Hours    : " + $rel.PowerOnHours + " hrs") }
                if ($null -ne $rel.ReadErrorsTotal) { Write-Host ("  Read/Write Errors : R=" + $rel.ReadErrorsTotal + " / W=" + $rel.WriteErrorsTotal) }
            }
        } catch {}
    }
}

function Invoke-DriverBackupRestore {
    if (-not (Require-AdminNotice "Driver Backup / Restore")) { return }
    Write-Host "=== DRIVER BACKUP & RESTORE ===" -ForegroundColor Cyan
    Write-Host "1. Export (Backup) all Windows drivers to a folder"
    Write-Host "2. Import (Restore/Install) drivers from a folder"
    $c = Read-Host "Option [1 / 2]"
    if ($c -eq "1") {
        $dest = Read-Host "Backup folder path daalein (e.g. D:\DriversBackup)"
        if ([string]::IsNullOrWhiteSpace($dest)) { return }
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        & pnputil /export-driver * "$dest"
        Write-Host ("[OK] Drivers exported to: " + $dest) -ForegroundColor Green
    } elseif ($c -eq "2") {
        $src = Read-Host "Saved Drivers folder path daalein (e.g. D:\DriversBackup)"
        if (-not (Test-Path $src)) { Write-Host "Folder nahi mila." -ForegroundColor Red; return }
        & pnputil /add-driver "$src\*.inf" /subdirs /install
        Write-Host "[OK] Driver restore complete." -ForegroundColor Green
    }
}

function Invoke-PreFormatBackup {
    Write-Host "=== PRE-FORMAT BACKUP (WI-FI KEYS, APPS, OEM KEY, DATA) ===" -ForegroundColor Cyan
    $dest = Read-Host "Backup kahan save karein? Path daalein (e.g. E:\CustomerBackup)"
    if ([string]::IsNullOrWhiteSpace($dest)) { return }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null

    $wifiDir = Join-Path $dest "WiFi_Profiles"
    New-Item -ItemType Directory -Path $wifiDir -Force | Out-Null
    $null = & netsh wlan export profile folder="$wifiDir" key=clear 2>&1

    $infoFile = Join-Path $dest "System_Keys_And_Apps.txt"
    $buf = New-Object System.Collections.Generic.List[string]
    $sl = Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue
    if ($sl -and $sl.OA3xOriginalProductKey) {
        $buf.Add("OEM BIOS Windows Key: " + $sl.OA3xOriginalProductKey)
    }
    $buf.Add("`n--- Installed Programs ---")
    Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName } | Sort-Object DisplayName | ForEach-Object { $buf.Add($_.DisplayName + " (" + $_.DisplayVersion + ")") }
    $buf | Set-Content -Path $infoFile -Encoding UTF8
    Write-Host "[OK] Wi-Fi passwords & installed apps list saved!" -ForegroundColor Green

    $copyData = Read-Host "Kya Desktop, Documents, Pictures, Downloads bhi copy karein? [Y/N]"
    if ($copyData -eq "Y" -or $copyData -eq "y") {
        foreach ($f in @("Desktop", "Documents", "Pictures", "Downloads")) {
            $srcF = Join-Path $env:USERPROFILE $f
            $dstF = Join-Path $dest ("UserData\" + $f)
            if (Test-Path $srcF) {
                Write-Host ("Copying " + $f + "...") -ForegroundColor Cyan
                $null = & robocopy "$srcF" "$dstF" /E /R:1 /W:1 /NP /NFL /NDL
            }
        }
        Write-Host "[OK] User data backup complete!" -ForegroundColor Green
    }
}

function Invoke-WindowsRepair {
    if (-not (Require-AdminNotice "Windows Corrupt Repair")) { return }
    Write-Host "=== WINDOWS SYSTEM FILE REPAIR (DISM + SFC) ===" -ForegroundColor Cyan
    & DISM /Online /Cleanup-Image /RestoreHealth
    & sfc /scannow
    Write-Host "[OK] System repair scan complete." -ForegroundColor Green
}

function Invoke-SpeedCleanup {
    Write-Host "=== JUNK CLEANUP & STARTUP CHECK ===" -ForegroundColor Cyan
    $paths = @($env:TEMP, "$env:SystemRoot\Temp", "$env:SystemRoot\Prefetch")
    foreach ($p in $paths) {
        if (Test-Path $p) {
            Write-Host ("Cleaning: " + $p) -ForegroundColor Gray
            Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    try { Clear-RecycleBin -Force -ErrorAction SilentlyContinue } catch {}
    Write-Host "`n--- Startup Programs (Slow Boot Check) ---" -ForegroundColor Yellow
    Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue | Select-Object Name, Location, Command | Format-Table -AutoSize
    Write-Host "[OK] Cleanup complete!" -ForegroundColor Green
}

function Invoke-PrinterSpoolerFix {
    if (-not (Require-AdminNotice "Printer Spooler Fix")) { return }
    Write-Host "=== PRINTER SPOOLER FIX ===" -ForegroundColor Cyan
    Stop-Service -Name Spooler -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
    Start-Service -Name Spooler -ErrorAction SilentlyContinue
    Write-Host "[OK] Print queue cleared & Spooler restarted!" -ForegroundColor Green
}

function Invoke-PostFormatApps {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "[!] winget installed nahi hai (App Installer Microsoft Store se update karein)." -ForegroundColor Red
        return
    }
    Write-Host "=== POST-FORMAT ESSENTIAL APPS (WINGET) ===" -ForegroundColor Cyan
    Write-Host "Install hoga: Google Chrome, VLC, 7-Zip, Adobe Acrobat Reader, AnyDesk"
    $ok = Read-Host "Install start karein? [Y/N]"
    if ($ok -ne "Y" -and $ok -ne "y") { return }
    $pkgs = @("Google.Chrome", "VideoLAN.VLC", "7zip.7zip", "Adobe.Acrobat.Reader.64-bit", "AnyDeskSoftwareGmbH.AnyDesk")
    foreach ($id in $pkgs) {
        Write-Host ("Installing " + $id + "...") -ForegroundColor Cyan
        & winget install -e --id $id --accept-package-agreements --accept-source-agreements
    }
    Write-Host "[OK] Apps installation finished!" -ForegroundColor Green
}

while ($true) {
    Clear-Host
    $adm = if (Test-IsAdmin) { "ADMIN MODE" } else { "USER MODE (Some tools need Admin)" }
    Write-Host "============================================================================" -ForegroundColor Magenta
    Write-Host ("                  SHOP MASTER TOOLKIT  [" + $adm + "]") -ForegroundColor White
    Write-Host "============================================================================" -ForegroundColor Magenta
    Write-Host "  1.  Laptop Full Checkup (CPU, RAM, SSD, GPU, License, Battery)"
    Write-Host "  2.  Battery Health % Check"
    Write-Host "  3.  Hard Disk / Pendrive Repair & Full NTFS Format (OS Protected)"
    Write-Host "  4.  Wi-Fi & Network Repair / Reset"
    Write-Host "  5.  Disk SMART Health Check (No Data Loss)"
    Write-Host "  6.  Driver Backup & Restore (Format se pehle / baad)"
    Write-Host "  7.  Pre-Format Backup (Wi-Fi Keys, Apps, OEM Key, Data)"
    Write-Host "  8.  Windows Corrupt File Repair (DISM + SFC)"
    Write-Host "  9.  Junk Speed Cleanup & Startup List"
    Write-Host "  10. Printer Spooler Queue Clear & Fix"
    Write-Host "  11. Post-Format Essential Apps Installer (Chrome, VLC, 7-Zip, etc.)"
    Write-Host "  Q.  Exit"
    Write-Host "----------------------------------------------------------------------------"
    $choice = Read-Host "Select Option"

    switch ($choice) {
        "1"  { Show-LaptopFullCheck; Pause-Shop }
        "2"  { Show-BatteryHealth; Pause-Shop }
        "3"  { Invoke-DiskRepairNTFS; Pause-Shop }
        "4"  { Invoke-WiFiRepair; Pause-Shop }
        "5"  { Show-DiskSmartHealth; Pause-Shop }
        "6"  { Invoke-DriverBackupRestore; Pause-Shop }
        "7"  { Invoke-PreFormatBackup; Pause-Shop }
        "8"  { Invoke-WindowsRepair; Pause-Shop }
        "9"  { Invoke-SpeedCleanup; Pause-Shop }
        "10" { Invoke-PrinterSpoolerFix; Pause-Shop }
        "11" { Invoke-PostFormatApps; Pause-Shop }
        "Q"  { return }
        "q"  { return }
        default { Write-Host "Invalid choice." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}
