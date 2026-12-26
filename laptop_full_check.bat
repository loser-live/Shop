@echo off
setlocal EnableExtensions
title Laptop Full Checkup Report (Shop Tool)
color 0B

echo ============================================================================
echo                    LAPTOP FULL CHECKUP - SHOP DIAGNOSTIC
echo ============================================================================
echo Collecting hardware, SSD/HDD, RAM, GPU, license ^& battery details...
echo.

set "XMLFILE=%TEMP%\shop_full_bat.xml"
set "PSCHECK=%TEMP%\shop_full_check.ps1"
set "OUTTXT=%TEMP%\shop_full_report.txt"
if exist "%XMLFILE%" del /q "%XMLFILE%" >nul 2>&1
if exist "%PSCHECK%" del /q "%PSCHECK%" >nul 2>&1
if exist "%OUTTXT%" del /q "%OUTTXT%" >nul 2>&1

powercfg /batteryreport /xml /output "%XMLFILE%" >nul 2>&1

> "%PSCHECK%" echo param([string]$xmlPath, [string]$outPath)
>> "%PSCHECK%" echo $lines = New-Object System.Collections.Generic.List[string]
>> "%PSCHECK%" echo function Add-Line([string]$text, [string]$color = 'White') {
>> "%PSCHECK%" echo     Write-Host $text -ForegroundColor $color
>> "%PSCHECK%" echo     $script:lines.Add($text)
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
>> "%PSCHECK%" echo $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
>> "%PSCHECK%" echo $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
>> "%PSCHECK%" echo $cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo $gpu = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [1] SYSTEM ^& WINDOWS ---' 'Cyan'
>> "%PSCHECK%" echo if ($cs) { Add-Line ('Brand / Model   : ' + $cs.Manufacturer + ' ' + $cs.Model) }
>> "%PSCHECK%" echo if ($bios) { Add-Line ('Serial Number   : ' + $bios.SerialNumber + '  ^|  BIOS: ' + $bios.SMBIOSBIOSVersion) }
>> "%PSCHECK%" echo if ($os) { Add-Line ('Windows         : ' + $os.Caption + ' (' + $os.OSArchitecture + ', Build ' + $os.BuildNumber + ')') }
>> "%PSCHECK%" echo $lic = Get-CimInstance SoftwareLicensingProduct -ErrorAction SilentlyContinue ^| Where-Object { $_.ApplicationID -eq '55c92734-d682-4d71-983e-d6ec3f16059f' -and $_.PartialProductKey } ^| Select-Object -First 1
>> "%PSCHECK%" echo if ($lic) {
>> "%PSCHECK%" echo     $ls = switch ($lic.LicenseStatus) { 1 { 'ACTIVATED (Licensed)' } 0 { 'NOT ACTIVATED' } 2 { 'Grace Period' } 5 { 'Notification Mode' } default { 'Status ' + $lic.LicenseStatus } }
>> "%PSCHECK%" echo     $lc = if ($lic.LicenseStatus -eq 1) { 'Green' } else { 'Yellow' }
>> "%PSCHECK%" echo     Add-Line ('Activation      : ' + $ls + '  (Key ends: ' + $lic.PartialProductKey + ')') $lc
>> "%PSCHECK%" echo } else { Add-Line 'Activation      : Not found / Unlicensed' 'Yellow' }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [2] PROCESSOR (CPU) ---' 'Cyan'
>> "%PSCHECK%" echo foreach ($c in $cpu) {
>> "%PSCHECK%" echo     Add-Line ('CPU             : ' + $c.Name.Trim())
>> "%PSCHECK%" echo     Add-Line ('Cores / Threads : ' + $c.NumberOfCores + ' Cores / ' + $c.NumberOfLogicalProcessors + ' Threads  ^|  Max Clock: ' + [math]::Round($c.MaxClockSpeed / 1000, 2) + ' GHz')
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [3] MEMORY (RAM) ---' 'Cyan'
>> "%PSCHECK%" echo $totRam = if ($cs) { [math]::Round($cs.TotalPhysicalMemory / 1GB, 2) } else { 0 }
>> "%PSCHECK%" echo Add-Line ('Total RAM       : ' + $totRam + ' GB  (Sticks Detected: ' + $ram.Count + ')') 'White'
>> "%PSCHECK%" echo foreach ($m in $ram) {
>> "%PSCHECK%" echo     $mType = switch ([int]$m.SMBIOSMemoryType) { 20 { 'DDR' } 21 { 'DDR2' } 24 { 'DDR3' } 26 { 'DDR4' } 34 { 'DDR5' } default { 'RAM' } }
>> "%PSCHECK%" echo     $spd = if ($m.ConfiguredClockSpeed) { $m.ConfiguredClockSpeed } else { $m.Speed }
>> "%PSCHECK%" echo     $slot = if ($m.DeviceLocator) { $m.DeviceLocator } else { 'Slot' }
>> "%PSCHECK%" echo     $mfg = if ($m.Manufacturer) { $m.Manufacturer.Trim() } else { '' }
>> "%PSCHECK%" echo     Add-Line ('  - ' + $slot + ': ' + [math]::Round($m.Capacity / 1GB, 1) + ' GB ' + $mType + ' @ ' + $spd + ' MHz ' + $mfg)
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [4] STORAGE (SSD / HDD HEALTH) ---' 'Cyan'
>> "%PSCHECK%" echo $pds = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo if ($pds.Count -gt 0) {
>> "%PSCHECK%" echo     foreach ($pd in $pds) {
>> "%PSCHECK%" echo         $sz = [math]::Round($pd.Size / 1GB, 1)
>> "%PSCHECK%" echo         $hc = if ($pd.HealthStatus -eq 'Healthy') { 'Green' } else { 'Red' }
>> "%PSCHECK%" echo         Add-Line ('  - ' + $pd.FriendlyName + '  ^|  ' + $sz + ' GB  ^|  ' + $pd.MediaType + '/' + $pd.BusType + '  ^|  Health: ' + $pd.HealthStatus + ' (' + $pd.OperationalStatus + ')') $hc
>> "%PSCHECK%" echo     }
>> "%PSCHECK%" echo } else {
>> "%PSCHECK%" echo     Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue ^| ForEach-Object {
>> "%PSCHECK%" echo         Add-Line ('  - ' + $_.Model + '  ^|  ' + [math]::Round($_.Size / 1GB, 1) + ' GB  ^|  Status: ' + $_.Status)
>> "%PSCHECK%" echo     }
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo $vols = @(Get-Volume -ErrorAction SilentlyContinue ^| Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } ^| Sort-Object DriveLetter)
>> "%PSCHECK%" echo foreach ($v in $vols) {
>> "%PSCHECK%" echo     Add-Line ('    Drive ' + $v.DriveLetter + ':  Free ' + [math]::Round($v.SizeRemaining / 1GB, 1) + ' GB / ' + [math]::Round($v.Size / 1GB, 1) + ' GB (' + $v.FileSystem + ')') 'Gray'
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [5] GRAPHICS (GPU) ^& DISPLAY ---' 'Cyan'
>> "%PSCHECK%" echo foreach ($g in $gpu) {
>> "%PSCHECK%" echo     $res = if ($g.CurrentHorizontalResolution) { [string]$g.CurrentHorizontalResolution + 'x' + $g.CurrentVerticalResolution + ' @ ' + $g.CurrentRefreshRate + 'Hz' } else { 'Inactive/Secondary' }
>> "%PSCHECK%" echo     Add-Line ('  - ' + $g.Name + '  ^|  Display: ' + $res)
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [6] BATTERY HEALTH ---' 'Cyan'
>> "%PSCHECK%" echo $wb = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo if ($wb.Count -gt 0) {
>> "%PSCHECK%" echo     $chg = ($wb ^| ForEach-Object { [string]$_.EstimatedChargeRemaining + '%%' }) -join ', '
>> "%PSCHECK%" echo     Add-Line ('Live Charge     : ' + $chg)
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo $batDone = $false
>> "%PSCHECK%" echo if (Test-Path $xmlPath) {
>> "%PSCHECK%" echo     try {
>> "%PSCHECK%" echo         [xml]$doc = Get-Content -Path $xmlPath -Raw
>> "%PSCHECK%" echo         $bats = @($doc.BatteryReport.Batteries.Battery) ^| Where-Object { $_ -ne $null -and [double]$_.DesignCapacity -gt 0 }
>> "%PSCHECK%" echo         $i = 1
>> "%PSCHECK%" echo         foreach ($b in $bats) {
>> "%PSCHECK%" echo             $batDone = $true
>> "%PSCHECK%" echo             $des = [double]$b.DesignCapacity; $full = [double]$b.FullChargeCapacity
>> "%PSCHECK%" echo             $pct = [math]::Round(($full / $des) * 100, 1)
>> "%PSCHECK%" echo             $cyc = if ($b.CycleCount -and $b.CycleCount -ne '0') { $b.CycleCount } else { 'N/A' }
>> "%PSCHECK%" echo             $col = if ($pct -ge 85) { 'Green' } elseif ($pct -ge 70) { 'Cyan' } elseif ($pct -ge 50) { 'Yellow' } else { 'Red' }
>> "%PSCHECK%" echo             Add-Line ('Battery #' + $i + '      : Health ' + $pct + '%%  (Full ' + [math]::Round($full) + ' / Design ' + [math]::Round($des) + ' mWh, Cycles: ' + $cyc + ')') $col
>> "%PSCHECK%" echo             $i++
>> "%PSCHECK%" echo         }
>> "%PSCHECK%" echo     } catch {}
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo if (-not $batDone) {
>> "%PSCHECK%" echo     try {
>> "%PSCHECK%" echo         $sd = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -ErrorAction Stop)
>> "%PSCHECK%" echo         $fc = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop)
>> "%PSCHECK%" echo         for ($i = 0; $i -lt $sd.Count; $i++) {
>> "%PSCHECK%" echo             $des = [double]$sd[$i].DesignedCapacity
>> "%PSCHECK%" echo             $full = if ($i -lt $fc.Count) { [double]$fc[$i].FullChargedCapacity } else { 0 }
>> "%PSCHECK%" echo             if ($des -gt 0 -and $full -gt 0) {
>> "%PSCHECK%" echo                 $batDone = $true
>> "%PSCHECK%" echo                 $pct = [math]::Round(($full / $des) * 100, 1)
>> "%PSCHECK%" echo                 $col = if ($pct -ge 85) { 'Green' } elseif ($pct -ge 70) { 'Cyan' } elseif ($pct -ge 50) { 'Yellow' } else { 'Red' }
>> "%PSCHECK%" echo                 Add-Line ('Battery #' + ($i + 1) + '      : Health ' + $pct + '%%  (Full ' + [math]::Round($full) + ' / Design ' + [math]::Round($des) + ' mWh)') $col
>> "%PSCHECK%" echo             }
>> "%PSCHECK%" echo         }
>> "%PSCHECK%" echo     } catch {}
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo if (-not $batDone) { Add-Line 'Battery         : Not detected (Desktop / Disconnected)' 'Yellow' }
>> "%PSCHECK%" echo Add-Line ''
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo Add-Line '--- [7] WI-FI, BLUETOOTH, CAMERA ^& AUDIO ---' 'Cyan'
>> "%PSCHECK%" echo $nets = @(Get-NetAdapter -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo foreach ($n in $nets) {
>> "%PSCHECK%" echo     if ($n.InterfaceDescription -match 'Virtual^|Hyper-V^|Loopback^|WAN Miniport') { continue }
>> "%PSCHECK%" echo     $nc = if ($n.Status -eq 'Up') { 'Green' } else { 'Gray' }
>> "%PSCHECK%" echo     Add-Line ('  - Net: ' + $n.Name + ' (' + $n.InterfaceDescription + ')  ^|  ' + $n.Status) $nc
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo $cam = @(Get-PnpDevice -Class Camera,Image -Status OK -ErrorAction SilentlyContinue)
>> "%PSCHECK%" echo Add-Line ('  - Camera      : ' + $(if ($cam.Count -gt 0) { ($cam.FriendlyName -join ', ') } else { 'Not detected / Disabled' }))
>> "%PSCHECK%" echo $bt = @(Get-PnpDevice -Class Bluetooth -Status OK -ErrorAction SilentlyContinue ^| Select-Object -First 1)
>> "%PSCHECK%" echo Add-Line ('  - Bluetooth   : ' + $(if ($bt.Count -gt 0) { 'OK (' + $bt[0].FriendlyName + ')' } else { 'Not detected / Disabled' }))
>> "%PSCHECK%" echo $aud = @(Get-PnpDevice -Class AudioEndpoint -Status OK -ErrorAction SilentlyContinue ^| Select-Object -First 2)
>> "%PSCHECK%" echo Add-Line ('  - Audio       : ' + $(if ($aud.Count -gt 0) { ($aud.FriendlyName -join ', ') } else { 'Not detected' }))
>> "%PSCHECK%" echo.
>> "%PSCHECK%" echo $lines ^| Set-Content -Path $outPath -Encoding UTF8

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSCHECK%" "%XMLFILE%" "%OUTTXT%"

echo ============================================================================
for /f %%T in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmm"') do set "TS=%%T"
set "SAVE="
set /p "SAVE=Report TXT file Desktop par save karni hai? [S = Save / Enter = Exit]: "
if /i "%SAVE%"=="S" (
    copy /y "%OUTTXT%" "%USERPROFILE%\Desktop\Laptop_Report_%TS%.txt" >nul 2>&1
    if exist "%USERPROFILE%\Desktop\Laptop_Report_%TS%.txt" (
        echo Saved: "%USERPROFILE%\Desktop\Laptop_Report_%TS%.txt"
    ) else (
        copy /y "%OUTTXT%" "%~dp0Laptop_Report_%TS%.txt" >nul 2>&1
        echo Saved: "%~dp0Laptop_Report_%TS%.txt"
    )
    pause
)

if exist "%XMLFILE%" del /q "%XMLFILE%" >nul 2>&1
if exist "%PSCHECK%" del /q "%PSCHECK%" >nul 2>&1
if exist "%OUTTXT%" del /q "%OUTTXT%" >nul 2>&1
exit /b 0
