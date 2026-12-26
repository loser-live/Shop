@echo off
setlocal EnableExtensions EnableDelayedExpansion
title Shop Wi-Fi & Network Reset / Repair Tool
color 09

:: Auto-elevate to Administrator
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator permission...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:MENU
cls
echo ============================================================================
echo               WI-FI ^& NETWORK REPAIR / RESET TOOL (SHOP USE)
echo ============================================================================
echo.
echo [Current Network ^& Wi-Fi Adapter Status]

set "PSSTAT=%TEMP%\shop_wifi_stat.ps1"
> "%PSSTAT%" echo $wifi = @(Get-NetAdapter -ErrorAction SilentlyContinue ^| Where-Object { $_.InterfaceDescription -match 'Wi-Fi^|Wireless^|WLAN^|802\.11' -or $_.Name -match 'Wi-Fi^|WLAN' -or $_.PhysicalMediaType -match '802\.11' })
>> "%PSSTAT%" echo if ($wifi.Count -eq 0) {
>> "%PSSTAT%" echo     Write-Host '  [!] Koi active/visible Wi-Fi adapter nahi mila!' -ForegroundColor Red
>> "%PSSTAT%" echo } else {
>> "%PSSTAT%" echo     foreach ($w in $wifi) {
>> "%PSSTAT%" echo         $col = if ($w.Status -eq 'Up') { 'Green' } else { 'Yellow' }
>> "%PSSTAT%" echo         Write-Host ('  Wi-Fi Adapter : ' + $w.Name + '  ^|  ' + $w.InterfaceDescription + '  ^|  Status: ' + $w.Status) -ForegroundColor $col
>> "%PSSTAT%" echo     }
>> "%PSSTAT%" echo }
>> "%PSSTAT%" echo $pnp = @(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue ^| Where-Object { $_.FriendlyName -match 'Wi-Fi^|Wireless^|WLAN^|802\.11' })
>> "%PSSTAT%" echo foreach ($d in $pnp) {
>> "%PSSTAT%" echo     if ($d.Status -ne 'OK') {
>> "%PSSTAT%" echo         Write-Host ('  [DRIVER ISSUE] ' + $d.FriendlyName + '  ^|  Status: ' + $d.Status + '  ^|  Problem: ' + $d.Problem) -ForegroundColor Red
>> "%PSSTAT%" echo     }
>> "%PSSTAT%" echo }
>> "%PSSTAT%" echo $svc = Get-Service -Name WlanSvc -ErrorAction SilentlyContinue
>> "%PSSTAT%" echo if ($svc) { Write-Host ('  WlanSvc       : ' + $svc.Status + ' (StartType: ' + $svc.StartType + ')') -ForegroundColor Cyan }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSSTAT%"

echo.
echo ----------------------------------------------------------------------------
echo   1. Quick Wi-Fi ^& Network Fix  (Saved Wi-Fi passwords DELETE NAHI honge)
echo      - Winsock, TCP/IP, DNS, Proxy reset + Wi-Fi adapter ^& WlanSvc restart
echo.
echo   2. Deep Full Network Reset   (Windows Network Reset - netcfg -d)
echo      - Sabhi network adapters reinstall karega (Restart zaroori hoga)
echo      - Note: Saved Wi-Fi passwords clear ho sakte hain
echo.
echo   3. Wi-Fi Driver ^& Hardware Rescan only
echo   Q. Exit
echo ----------------------------------------------------------------------------
set "CH="
set /p "CH=Option chunein [1 / 2 / 3 / Q]: "

if /i "%CH%"=="1" goto :QUICK_FIX
if /i "%CH%"=="2" goto :DEEP_RESET
if /i "%CH%"=="3" goto :RESCAN_ONLY
if /i "%CH%"=="Q" goto :DONE
goto :MENU

:QUICK_FIX
echo.
echo [1/5] Winsock, IP stack, DNS aur Proxy reset ho raha hai...
netsh winhttp reset proxy >nul 2>&1
ipconfig /release >nul 2>&1
ipconfig /flushdns >nul 2>&1
arp -d * >nul 2>&1
netsh winsock reset
netsh int ip reset
netsh int ipv6 reset >nul 2>&1

echo.
echo [2/5] WlanSvc, DHCP aur DNS services Auto-Start ^& Restart ho rahi hain...
sc config WlanSvc start= auto >nul 2>&1
sc config Dhcp start= auto >nul 2>&1
sc config Dnscache start= auto >nul 2>&1
sc config NlaSvc start= auto >nul 2>&1
net stop WlanSvc >nul 2>&1
net start WlanSvc >nul 2>&1
net start Dhcp >nul 2>&1
net start Dnscache >nul 2>&1

echo.
echo [3/5] Wi-Fi adapter Enable ^& Restart ho raha hai...
set "PSWIFI=%TEMP%\shop_wifi_fix.ps1"
> "%PSWIFI%" echo $pnp = @(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue ^| Where-Object { $_.FriendlyName -match 'Wi-Fi^|Wireless^|WLAN^|802\.11' })
>> "%PSWIFI%" echo foreach ($d in $pnp) {
>> "%PSWIFI%" echo     if ($d.Status -eq 'Error' -or $d.Problem -eq 'CM_PROB_DISABLED') {
>> "%PSWIFI%" echo         try { Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue } catch {}
>> "%PSWIFI%" echo     }
>> "%PSWIFI%" echo }
>> "%PSWIFI%" echo $wifi = @(Get-NetAdapter -ErrorAction SilentlyContinue ^| Where-Object { $_.InterfaceDescription -match 'Wi-Fi^|Wireless^|WLAN^|802\.11' -or $_.Name -match 'Wi-Fi^|WLAN' -or $_.PhysicalMediaType -match '802\.11' })
>> "%PSWIFI%" echo foreach ($w in $wifi) {
>> "%PSWIFI%" echo     Write-Host ('Restarting: ' + $w.Name) -ForegroundColor Cyan
>> "%PSWIFI%" echo     try { Enable-NetAdapter -Name $w.Name -Confirm:$false -ErrorAction SilentlyContinue } catch {}
>> "%PSWIFI%" echo     Start-Sleep -Seconds 1
>> "%PSWIFI%" echo     try { Restart-NetAdapter -Name $w.Name -Confirm:$false -ErrorAction SilentlyContinue } catch {}
>> "%PSWIFI%" echo }

powershell -NoProfile -ExecutionPolicy Bypass -File "%PSWIFI%"

echo.
echo [4/5] IP renew ^& Hardware rescan...
pnputil /scan-devices >nul 2>&1
ipconfig /renew >nul 2>&1

echo.
echo [5/5] Quick Fix complete!
echo Agar abhi bhi Wi-Fi kaam na kare toh laptop Restart karein ya Option 2 (Deep Reset) chalayein.
del /q "%PSWIFI%" >nul 2>&1
pause
goto :MENU

:DEEP_RESET
echo.
echo [WARNING] Option 2 Windows ke sabhi network adapters reset/reinstall karega.
set "CONF="
set /p "CONF=Aage badhne ke liye YES likhein: "
if /i not "%CONF%"=="YES" goto :MENU

echo.
echo Running Deep Network Reset...
netsh winhttp reset proxy >nul 2>&1
ipconfig /flushdns >nul 2>&1
netsh winsock reset
netsh int ip reset
netsh int ipv6 reset >nul 2>&1
netcfg -d
pnputil /scan-devices >nul 2>&1

echo.
echo [OK] Deep Network Reset complete!
echo Network adapters wapas load hone ke liye PC RESTART karna zaroori hai.
set "REB="
set /p "REB=Kya abhi PC Restart karein? [Y/N]: "
if /i "%REB%"=="Y" (
    del /q "%PSSTAT%" >nul 2>&1
    shutdown /r /t 5 /c "Network reset complete. Restarting Windows..."
    exit /b 0
)
pause
goto :MENU

:RESCAN_ONLY
echo.
echo Hardware ^& Wi-Fi drivers scan ho rahe hain...
pnputil /scan-devices
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-PnpDevice -Class Net | Select-Object Status, FriendlyName, InstanceId | Format-Table -AutoSize"
pause
goto :MENU

:DONE
if exist "%PSSTAT%" del /q "%PSSTAT%" >nul 2>&1
exit /b 0
