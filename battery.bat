@echo off
setlocal EnableExtensions
title Laptop Battery Health Checker
color 0A

echo ============================================================
echo              LAPTOP BATTERY HEALTH CHECKER
echo ============================================================
echo Generating battery report... please wait...
echo.

set "XMLFILE=%TEMP%\bat_health_report.xml"
set "PSBAT=%TEMP%\bat_health_check.ps1"
if exist "%XMLFILE%" del /q "%XMLFILE%" >nul 2>&1
if exist "%PSBAT%" del /q "%PSBAT%" >nul 2>&1

powercfg /batteryreport /xml /output "%XMLFILE%" >nul 2>&1

> "%PSBAT%" echo param([string]$xmlPath)
>> "%PSBAT%" echo $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
>> "%PSBAT%" echo if ($cs) { Write-Host ('Laptop Model : ' + $cs.Manufacturer + ' ' + $cs.Model) -ForegroundColor Cyan }
>> "%PSBAT%" echo $wb = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
>> "%PSBAT%" echo if ($wb.Count -gt 0) {
>> "%PSBAT%" echo     $chg = ($wb ^| ForEach-Object { [string]$_.EstimatedChargeRemaining + '%%' }) -join ', '
>> "%PSBAT%" echo     Write-Host ('Live Charge  : ' + $chg) -ForegroundColor White
>> "%PSBAT%" echo }
>> "%PSBAT%" echo Write-Host ''
>> "%PSBAT%" echo $printed = $false
>> "%PSBAT%" echo if (Test-Path $xmlPath) {
>> "%PSBAT%" echo     try {
>> "%PSBAT%" echo         [xml]$doc = Get-Content -Path $xmlPath -Raw
>> "%PSBAT%" echo         $bats = @($doc.BatteryReport.Batteries.Battery) ^| Where-Object { $_ -ne $null -and [double]$_.DesignCapacity -gt 0 }
>> "%PSBAT%" echo         if ($bats.Count -gt 0) {
>> "%PSBAT%" echo             $printed = $true
>> "%PSBAT%" echo             $idx = 1; $sumDesign = 0; $sumFull = 0
>> "%PSBAT%" echo             foreach ($b in $bats) {
>> "%PSBAT%" echo                 $des = [double]$b.DesignCapacity
>> "%PSBAT%" echo                 $full = [double]$b.FullChargeCapacity
>> "%PSBAT%" echo                 $sumDesign += $des; $sumFull += $full
>> "%PSBAT%" echo                 $pct = if ($des -gt 0) { [math]::Round(($full / $des) * 100, 1) } else { 0 }
>> "%PSBAT%" echo                 $cyc = if ($b.CycleCount -and $b.CycleCount -ne '0') { $b.CycleCount } else { 'N/A' }
>> "%PSBAT%" echo                 $status = if ($pct -ge 85) { 'EXCELLENT' } elseif ($pct -ge 70) { 'GOOD' } elseif ($pct -ge 50) { 'AVERAGE / WEAK' } else { 'REPLACE SOON' }
>> "%PSBAT%" echo                 $col = if ($pct -ge 85) { 'Green' } elseif ($pct -ge 70) { 'Cyan' } elseif ($pct -ge 50) { 'Yellow' } else { 'Red' }
>> "%PSBAT%" echo                 Write-Host ('--- Battery #' + $idx + ' ---') -ForegroundColor Gray
>> "%PSBAT%" echo                 if ($b.Id) { Write-Host ('Name / ID            : ' + $b.Id) }
>> "%PSBAT%" echo                 if ($b.Manufacturer) { Write-Host ('Manufacturer         : ' + $b.Manufacturer) }
>> "%PSBAT%" echo                 if ($b.Chemistry) { Write-Host ('Chemistry            : ' + $b.Chemistry) }
>> "%PSBAT%" echo                 Write-Host ('Design Capacity      : ' + [math]::Round($des) + ' mWh')
>> "%PSBAT%" echo                 Write-Host ('Full Charge Capacity : ' + [math]::Round($full) + ' mWh')
>> "%PSBAT%" echo                 Write-Host ('Cycle Count          : ' + $cyc)
>> "%PSBAT%" echo                 Write-Host ('Battery Health       : ' + $pct + '%%  [' + $status + ']') -ForegroundColor $col
>> "%PSBAT%" echo                 Write-Host ''
>> "%PSBAT%" echo                 $idx++
>> "%PSBAT%" echo             }
>> "%PSBAT%" echo             if ($bats.Count -gt 1 -and $sumDesign -gt 0) {
>> "%PSBAT%" echo                 $tot = [math]::Round(($sumFull / $sumDesign) * 100, 1)
>> "%PSBAT%" echo                 Write-Host ('Combined Health      : ' + $tot + '%%') -ForegroundColor Yellow
>> "%PSBAT%" echo             }
>> "%PSBAT%" echo         }
>> "%PSBAT%" echo     } catch {}
>> "%PSBAT%" echo }
>> "%PSBAT%" echo if (-not $printed) {
>> "%PSBAT%" echo     try {
>> "%PSBAT%" echo         $sd = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -ErrorAction Stop)
>> "%PSBAT%" echo         $fc = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop)
>> "%PSBAT%" echo         $cc = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryCycleCount -ErrorAction SilentlyContinue)
>> "%PSBAT%" echo         for ($i = 0; $i -lt $sd.Count; $i++) {
>> "%PSBAT%" echo             $des = [double]$sd[$i].DesignedCapacity
>> "%PSBAT%" echo             $full = if ($i -lt $fc.Count) { [double]$fc[$i].FullChargedCapacity } else { 0 }
>> "%PSBAT%" echo             $cyc = if ($i -lt $cc.Count -and $cc[$i].CycleCount -gt 0) { $cc[$i].CycleCount } else { 'N/A' }
>> "%PSBAT%" echo             if ($des -gt 0 -and $full -gt 0) {
>> "%PSBAT%" echo                 $printed = $true
>> "%PSBAT%" echo                 $pct = [math]::Round(($full / $des) * 100, 1)
>> "%PSBAT%" echo                 $status = if ($pct -ge 85) { 'EXCELLENT' } elseif ($pct -ge 70) { 'GOOD' } elseif ($pct -ge 50) { 'AVERAGE / WEAK' } else { 'REPLACE SOON' }
>> "%PSBAT%" echo                 $col = if ($pct -ge 85) { 'Green' } elseif ($pct -ge 70) { 'Cyan' } elseif ($pct -ge 50) { 'Yellow' } else { 'Red' }
>> "%PSBAT%" echo                 Write-Host ('--- Battery #' + ($i + 1) + ' (WMI) ---') -ForegroundColor Gray
>> "%PSBAT%" echo                 Write-Host ('Design Capacity      : ' + [math]::Round($des) + ' mWh')
>> "%PSBAT%" echo                 Write-Host ('Full Charge Capacity : ' + [math]::Round($full) + ' mWh')
>> "%PSBAT%" echo                 Write-Host ('Cycle Count          : ' + $cyc)
>> "%PSBAT%" echo                 Write-Host ('Battery Health       : ' + $pct + '%%  [' + $status + ']') -ForegroundColor $col
>> "%PSBAT%" echo                 Write-Host ''
>> "%PSBAT%" echo             }
>> "%PSBAT%" echo         }
>> "%PSBAT%" echo     } catch {}
>> "%PSBAT%" echo }
>> "%PSBAT%" echo if (-not $printed) {
>> "%PSBAT%" echo     Write-Host '[!] Koi battery detect nahi hui (Desktop PC ya battery disconnected / driver missing).' -ForegroundColor Red
>> "%PSBAT%" echo }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSBAT%" "%XMLFILE%"

if exist "%XMLFILE%" del /q "%XMLFILE%" >nul 2>&1
if exist "%PSBAT%" del /q "%PSBAT%" >nul 2>&1
echo ============================================================
pause
