@echo off
setlocal EnableExtensions EnableDelayedExpansion
title Shop Disk Repair & Full NTFS Formatter (OS Disk Protected)
color 0E

:: Auto-elevate to Administrator
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator permission...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:MAIN_MENU
cls
echo ============================================================================
echo    HARD DISK / PENDRIVE PARTITION FIX ^& FULL NTFS FORMATTER (SHOP TOOL)
echo ============================================================================
echo   * Windows OS / Boot / System disk automatically BLOCKED rahegi.
echo   * Selected disk ka sara purana partition clean hokar full GB NTFS banega.
echo ============================================================================
echo.

:: Write helper PowerShell script to TEMP for safe & clean disk detection
set "PS1=%TEMP%\shop_disk_tool.ps1"
> "%PS1%" echo $sysDrive = ($env:SystemDrive).TrimEnd(':')
>> "%PS1%" echo $sysDiskNums = @()
>> "%PS1%" echo try { $p = Get-Partition -DriveLetter $sysDrive -ErrorAction SilentlyContinue; if ($p) { $sysDiskNums += $p.DiskNumber } } catch {}
>> "%PS1%" echo $disks = Get-Disk ^| Sort-Object Number
>> "%PS1%" echo foreach ($d in $disks) {
>> "%PS1%" echo     $isProt = ($d.IsBoot -or $d.IsSystem -or ($sysDiskNums -contains $d.Number))
>> "%PS1%" echo     $gb = [math]::Round($d.Size / 1GB, 2)
>> "%PS1%" echo     $tag = if ($isProt) { '[PROTECTED - OS/WINDOWS]' } else { '[SAFE TO FORMAT]' }
>> "%PS1%" echo     $col = if ($isProt) { 'Red' } else { 'Green' }
>> "%PS1%" echo     $st = $d.OperationalStatus
>> "%PS1%" echo     if ($d.IsOffline) { $st = 'Offline' }
>> "%PS1%" echo     if ($d.IsReadOnly) { $st = $st + '/ReadOnly' }
>> "%PS1%" echo     $line = ('  Disk {0,-2} ^| {1,8} GB ^| {2,-6} ^| {3,-12} ^| {4} ^| {5}' -f $d.Number, $gb, $d.BusType, $st, $d.FriendlyName, $tag)
>> "%PS1%" echo     Write-Host $line -ForegroundColor $col
>> "%PS1%" echo }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
echo.
echo ----------------------------------------------------------------------------
set "DNUM="
set /p "DNUM=Kaunsi Disk repair/format karni hai? Disk number likhein (ya Q to exit): "
if /i "%DNUM%"=="Q" goto :CLEAN_EXIT
if not defined DNUM goto :MAIN_MENU

:: Validate selection & check OS protection via PowerShell
set "PSCHECK=%TEMP%\shop_disk_check.ps1"
> "%PSCHECK%" echo param([string]$numStr)
>> "%PSCHECK%" echo $n = -1
>> "%PSCHECK%" echo if (-not [int]::TryParse($numStr, [ref]$n)) { Write-Host '[ERROR] Sahi number daalein (jaise 1 ya 2).' -ForegroundColor Red; exit 2 }
>> "%PSCHECK%" echo $d = Get-Disk -Number $n -ErrorAction SilentlyContinue
>> "%PSCHECK%" echo if (-not $d) { Write-Host ('[ERROR] Disk ' + $n + ' nahi mili.') -ForegroundColor Red; exit 2 }
>> "%PSCHECK%" echo $sysDrive = ($env:SystemDrive).TrimEnd(':')
>> "%PSCHECK%" echo $sysDiskNums = @()
>> "%PSCHECK%" echo try { $p = Get-Partition -DriveLetter $sysDrive -ErrorAction SilentlyContinue; if ($p) { $sysDiskNums += $p.DiskNumber } } catch {}
>> "%PSCHECK%" echo if ($d.IsBoot -or $d.IsSystem -or ($sysDiskNums -contains $d.Number)) {
>> "%PSCHECK%" echo     Write-Host ('[BLOCKED] Disk ' + $n + ' aapki Windows/OS disk hai! Isse format nahi kiya ja sakta.') -ForegroundColor Red
>> "%PSCHECK%" echo     exit 3
>> "%PSCHECK%" echo }
>> "%PSCHECK%" echo $gb = [math]::Round($d.Size / 1GB, 2)
>> "%PSCHECK%" echo Write-Host ('Selected: Disk ' + $n + ' - ' + $d.FriendlyName + ' (' + $gb + ' GB, ' + $d.BusType + ')') -ForegroundColor Cyan
>> "%PSCHECK%" echo if ($d.Size -gt 2199023255552) { exit 11 } else { exit 10 }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSCHECK%" "%DNUM%"
set "RC=%errorlevel%"

if %RC% lss 10 (
    echo.
    pause
    goto :MAIN_MENU
)

set "STYLE=mbr"
set "PSSTYLE=MBR"
if %RC% equ 11 (
    set "STYLE=gpt"
    set "PSSTYLE=GPT"
)

echo.
echo [WARNING] Disk %DNUM% ka SARA DATA delete hokar clean NTFS ban jayega!
set "CONF="
set /p "CONF=Confirm karne ke liye YES type karein (baki kuch bhi dabane par cancel): "
if /i not "%CONF%"=="YES" (
    echo Cancelled.
    pause
    goto :MAIN_MENU
)

echo.
echo [1/3] Disk %DNUM% ko online/read-write karke partition table clean ki ja rahi hai...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = Get-Disk -Number %DNUM% -ErrorAction SilentlyContinue; if ($d -and $d.IsOffline) { Set-Disk -Number %DNUM% -IsOffline $false -ErrorAction SilentlyContinue }; if ($d -and $d.IsReadOnly) { Set-Disk -Number %DNUM% -IsReadOnly $false -ErrorAction SilentlyContinue }" >nul 2>&1

set "DP=%TEMP%\shop_dp_script.txt"
> "%DP%" echo select disk %DNUM%
>> "%DP%" echo attributes disk clear readonly
>> "%DP%" echo clean
>> "%DP%" echo convert %STYLE%
>> "%DP%" echo create partition primary
>> "%DP%" echo format fs=ntfs quick override
>> "%DP%" echo assign

diskpart /s "%DP%"
set "DP_RC=%errorlevel%"

if %DP_RC% neq 0 (
    echo.
    echo [!] DiskPart me error aaya (code %DP_RC%^) - PowerShell bypass/force recovery try ho raha hai...
    set "PSFORCE=%TEMP%\shop_disk_force.ps1"
    > "!PSFORCE!" echo param([int]$n, [string]$st)
    >> "!PSFORCE!" echo $ErrorActionPreference = 'Continue'
    >> "!PSFORCE!" echo try { Set-Disk -Number $n -IsOffline $false -ErrorAction SilentlyContinue } catch {}
    >> "!PSFORCE!" echo try { Set-Disk -Number $n -IsReadOnly $false -ErrorAction SilentlyContinue } catch {}
    >> "!PSFORCE!" echo Start-Sleep -Seconds 1
    >> "!PSFORCE!" echo try {
    >> "!PSFORCE!" echo     Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false -ErrorAction Stop
    >> "!PSFORCE!" echo } catch {
    >> "!PSFORCE!" echo     Update-Disk -Number $n -ErrorAction SilentlyContinue
    >> "!PSFORCE!" echo     Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false -ErrorAction SilentlyContinue
    >> "!PSFORCE!" echo }
    >> "!PSFORCE!" echo Start-Sleep -Seconds 1
    >> "!PSFORCE!" echo try { Initialize-Disk -Number $n -PartitionStyle $st -ErrorAction Stop } catch {}
    >> "!PSFORCE!" echo $part = New-Partition -DiskNumber $n -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
    >> "!PSFORCE!" echo Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel 'Drive' -Confirm:$false -Force -ErrorAction Stop ^| Out-Null
    >> "!PSFORCE!" echo Write-Host '[OK] PowerShell force recovery succeeded!' -ForegroundColor Green

    powershell -NoProfile -ExecutionPolicy Bypass -File "!PSFORCE!" %DNUM% "%PSSTYLE%"
    del /q "!PSFORCE!" >nul 2>&1
)

echo.
echo [2/3] Disk refresh aur final size/health verify kiya ja raha hai...
set "PSRES=%TEMP%\shop_disk_result.ps1"
> "%PSRES%" echo param([int]$n)
>> "%PSRES%" echo Update-Disk -Number $n -ErrorAction SilentlyContinue
>> "%PSRES%" echo $d = Get-Disk -Number $n -ErrorAction SilentlyContinue
>> "%PSRES%" echo $pd = Get-PhysicalDisk ^| Where-Object { $_.DeviceId -eq "$n" }
>> "%PSRES%" echo if ($d) {
>> "%PSRES%" echo     Write-Host ('Disk ' + $n + ' Model      : ' + $d.FriendlyName)
>> "%PSRES%" echo     Write-Host ('Total Raw Size    : ' + [math]::Round($d.Size / 1GB, 2) + ' GB')
>> "%PSRES%" echo     Write-Host ('Partition Style   : ' + $d.PartitionStyle)
>> "%PSRES%" echo }
>> "%PSRES%" echo if ($pd) {
>> "%PSRES%" echo     $hc = if ($pd.HealthStatus -eq 'Healthy') { 'Green' } else { 'Red' }
>> "%PSRES%" echo     Write-Host ('Hardware Health   : ' + $pd.HealthStatus + ' (' + $pd.OperationalStatus + ')') -ForegroundColor $hc
>> "%PSRES%" echo }
>> "%PSRES%" echo $parts = Get-Partition -DiskNumber $n -ErrorAction SilentlyContinue ^| Where-Object { $_.DriveLetter }
>> "%PSRES%" echo foreach ($p in $parts) {
>> "%PSRES%" echo     $v = Get-Volume -Partition $p -ErrorAction SilentlyContinue
>> "%PSRES%" echo     if ($v) {
>> "%PSRES%" echo         Write-Host ('Ready Drive       : ' + $v.DriveLetter + ':\  |  ' + $v.FileSystem + '  |  Usable: ' + [math]::Round($v.Size / 1GB, 2) + ' GB  |  Free: ' + [math]::Round($v.SizeRemaining / 1GB, 2) + ' GB') -ForegroundColor Green
>> "%PSRES%" echo     }
>> "%PSRES%" echo }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSRES%" %DNUM%

echo.
echo [3/3] Complete.
del /q "%PS1%" "%PSCHECK%" "%DP%" "%PSRES%" >nul 2>&1
pause
goto :MAIN_MENU

:CLEAN_EXIT
del /q "%TEMP%\shop_disk_*.ps1" "%TEMP%\shop_dp_script.txt" >nul 2>&1
exit /b 0
