@echo off
setlocal EnableExtensions

:: ============================================================================
:: Block Windows Updates + Microsoft 365 / Office / Excel Updates & Internet
:: Run as Administrator (auto-prompts if opened normally)
:: ============================================================================

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

echo.
echo ========================================================================
echo   BLOCKING WINDOWS UPDATES + MICROSOFT 365 / EXCEL UPDATES & INTERNET
echo ========================================================================
echo.

:: ----------------------------------------------------------------------------
:: 1. Stop and Disable Windows Update Services
:: ----------------------------------------------------------------------------
echo [1/6] Stopping and disabling Windows Update services...

for %%S in (wuauserv UsoSvc bits dosvc) do (
    net stop %%S /y >nul 2>&1
    sc config %%S start= disabled >nul 2>&1
    reg add "HKLM\SYSTEM\CurrentControlSet\Services\%%S" /v Start /t REG_DWORD /d 4 /f >nul 2>&1
)

:: WaaSMedicSvc protects Windows Update - disable via Registry (Start = 4)
net stop WaaSMedicSvc /y >nul 2>&1
reg add "HKLM\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc" /v Start /t REG_DWORD /d 4 /f >nul 2>&1

:: ----------------------------------------------------------------------------
:: 2. Disable Windows Update via Group Policy Registry Keys
:: ----------------------------------------------------------------------------
echo [2/6] Applying Windows Update registry policies...

reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v DoNotConnectToWindowsUpdateInternetLocations /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v DisableWindowsUpdateAccess /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v SetDisableUXWUAccess /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v ExcludeWUDriversInQualityUpdate /t REG_DWORD /d 1 /f >nul 2>&1

reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v AUOptions /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoRebootWithLoggedOnUsers /t REG_DWORD /d 1 /f >nul 2>&1

:: Disable Delivery Optimization P2P downloads
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" /v DODownloadMode /t REG_DWORD /d 100 /f >nul 2>&1

:: ----------------------------------------------------------------------------
:: 3. Disable Windows Update & UpdateOrchestrator Scheduled Tasks
:: ----------------------------------------------------------------------------
echo [3/6] Disabling Windows Update scheduled tasks...

for %%T in (
    "\Microsoft\Windows\WindowsUpdate\Scheduled Start"
    "\Microsoft\Windows\WindowsUpdate\sih"
    "\Microsoft\Windows\WindowsUpdate\sihboot"
    "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan"
    "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task"
    "\Microsoft\Windows\UpdateOrchestrator\UpdateModelTask"
    "\Microsoft\Windows\UpdateOrchestrator\USO_UxBroker"
    "\Microsoft\Windows\UpdateOrchestrator\Report policies"
    "\Microsoft\Windows\WaaSMedic\PerformRemediation"
) do (
    schtasks /Change /TN %%T /DISABLE >nul 2>&1
)

:: ----------------------------------------------------------------------------
:: 4. Disable Microsoft 365 / Office / Excel Updates (Keep Apps Working)
:: ----------------------------------------------------------------------------
echo [4/6] Disabling Microsoft 365 / Office / Excel updates...

reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v enableautomaticupdates /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v hideupdatenotifications /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v hideenabledisableupdates /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate" /v preventteamsinstall /t REG_DWORD /d 1 /f >nul 2>&1

reg add "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" /v UpdatesEnabled /t REG_SZ /d False /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Updates" /v UpdatesEnabled /t REG_SZ /d False /f >nul 2>&1

:: Disable Office telemetry / connected experiences optional calls
reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v disconnectedstate /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v usercontentdisabled /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKCU\Software\Policies\Microsoft\office\16.0\common\privacy" /v downloadcontentdisabled /t REG_DWORD /d 2 /f >nul 2>&1

:: ----------------------------------------------------------------------------
:: 5. Disable Microsoft Office Update Scheduled Tasks
:: ----------------------------------------------------------------------------
echo [5/6] Disabling Office update scheduled tasks...

for %%T in (
    "\Microsoft\Office\Office Automatic Updates 2.0"
    "\Microsoft\Office\Office Feature Updates"
    "\Microsoft\Office\Office Feature Updates Logon"
    "\Microsoft\Office\OfficeTelemetryAgentFallBack2016"
    "\Microsoft\Office\OfficeTelemetryAgentLogOn2016"
) do (
    schtasks /Change /TN %%T /DISABLE >nul 2>&1
)

:: ----------------------------------------------------------------------------
:: 6. Block Internet Access via Windows Firewall (Outbound Rules)
:: ----------------------------------------------------------------------------
echo [6/6] Blocking Windows Update & Microsoft Office/Excel internet via Firewall...

:: Ensure Windows Firewall is enabled so block rules take effect
netsh advfirewall set allprofiles state on >nul 2>&1

:: Remove older duplicate rules from this script first
netsh advfirewall firewall delete rule name="Block_WU_Service" >nul 2>&1
netsh advfirewall firewall delete rule name="Block_WU_Exe" >nul 2>&1
netsh advfirewall firewall delete rule name="Block_Office_Internet" >nul 2>&1

:: Block Windows Update Services
for %%S in (wuauserv UsoSvc dosvc bits) do (
    netsh advfirewall firewall add rule name="Block_WU_Service" dir=out action=block service=%%S enable=yes >nul 2>&1
)

:: Block Windows Update Executables
for %%E in (
    "%SystemRoot%\System32\UsoClient.exe"
    "%SystemRoot%\System32\wuauclt.exe"
    "%SystemRoot%\System32\MusNotification.exe"
    "%SystemRoot%\System32\MusNotificationUx.exe"
    "%SystemRoot%\System32\WaaSMedicAgent.exe"
) do (
    if exist "%%~E" (
        netsh advfirewall firewall add rule name="Block_WU_Exe" dir=out action=block program="%%~E" enable=yes >nul 2>&1
    )
)

:: Block Microsoft 365 / Office / Excel / ClickToRun Executables (64-bit, 32-bit, Shared)
for %%D in (
    "%ProgramFiles%\Microsoft Office\root\Office16"
    "%ProgramFiles(x86)%\Microsoft Office\root\Office16"
    "%ProgramFiles%\Microsoft Office\Office16"
    "%ProgramFiles(x86)%\Microsoft Office\Office16"
    "%ProgramFiles%\Common Files\microsoft shared\ClickToRun"
    "%ProgramFiles(x86)%\Common Files\microsoft shared\ClickToRun"
) do (
    for %%F in (
        EXCEL.EXE
        WINWORD.EXE
        POWERPNT.EXE
        OUTLOOK.EXE
        ONENOTE.EXE
        MSACCESS.EXE
        MSPUB.EXE
        OfficeC2RClient.exe
        OfficeClickToRun.exe
        sdxhelper.exe
        MsoSync.exe
        AppVShNotify.exe
    ) do (
        if exist "%%~D\%%F" (
            netsh advfirewall firewall add rule name="Block_Office_Internet" dir=out action=block program="%%~D\%%F" enable=yes >nul 2>&1
        )
    )
)

echo.
echo ========================================================================
echo   DONE! Windows Updates + Office/Excel Updates & Internet are BLOCKED.
echo   Note: ClickToRunSvc is kept enabled so Excel/Word open normally.
echo   Please RESTART Windows once so all service changes take effect.
echo ========================================================================
echo.
pause
