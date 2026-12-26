@echo off
setlocal EnableExtensions EnableDelayedExpansion
title CP Plus (.cpv) to MP4 Converter (VLC Ready)
color 0B

echo ============================================================
echo   CPV to MP4 Converter (NVR / DVR Recordings - VLC Ready)
echo ============================================================
echo.

:: Locate ffmpeg (same folder as bat, Desktop, or PATH)
set "FFMPEG="
if exist "%~dp0ffmpeg.exe" set "FFMPEG=%~dp0ffmpeg.exe"
if not defined FFMPEG (
    where ffmpeg >nul 2>&1
    if !errorlevel! equ 0 set "FFMPEG=ffmpeg"
)

if not defined FFMPEG (
    echo [!] FFmpeg installed nahi mila.
    echo.
    where winget >nul 2>&1
    if !errorlevel! equ 0 (
        set /p "INST=Kya FFmpeg automatic install karein (winget se)? [Y/N]: "
        if /i "!INST!"=="Y" (
            echo Installing Gyan.FFmpeg...
            winget install -e --id Gyan.FFmpeg --accept-package-agreements --accept-source-agreements
            echo.
            echo Install complete hone ke baad is batch file ko dubara chalayein.
            pause
            exit /b 1
        )
    )
    echo Kripya FFmpeg install karein ya "ffmpeg.exe" ko isi folder me rakhein:
    echo   https://www.gyan.dev/ffmpeg/builds/  (ffmpeg-release-essentials.zip -> bin\ffmpeg.exe)
    echo.
    pause
    exit /b 1
)

set /a TOTAL=0
set /a SUCCESS=0
set /a FAILED=0

:: Check if files/folders were dragged and dropped onto the .bat
if "%~1"=="" goto :CHECK_LOCAL
:ARG_LOOP
if "%~1"=="" goto :SUMMARY
if exist "%~1\*" (
    echo Scanning folder: "%~1"
    for /r "%~1" %%F in (*.cpv) do (
        call :CONVERT_FILE "%%~fF"
    )
) else (
    if /i "%~x1"==".cpv" (
        call :CONVERT_FILE "%~f1"
    ) else (
        echo [SKIP] Sirf .cpv file support hoti hai: "%~nx1"
    )
)
shift
goto :ARG_LOOP

:CHECK_LOCAL

:: No drag-and-drop: check current folder first, otherwise ask user for folder/file path
set "FOUND_LOCAL=0"
for %%F in ("%~dp0*.cpv") do set "FOUND_LOCAL=1"

if "%FOUND_LOCAL%"=="1" (
    echo Current folder me .cpv files mili hain: "%~dp0"
    echo.
    for %%F in ("%~dp0*.cpv") do (
        call :CONVERT_FILE "%%~fF"
    )
    goto :SUMMARY
)

echo Usage:
echo   1) .cpv files ya folder ko seedha is .bat icon par Drag ^& Drop karein
echo   2) Ya neeche folder/file ka path paste karke Enter dabayein
echo.
set "TARGET="
set /p "TARGET=Folder ya .cpv file ka path daalein: "
if not defined TARGET goto :END
set "TARGET=%TARGET:"=%"

if exist "%TARGET%\*" (
    for /r "%TARGET%" %%F in (*.cpv) do (
        call :CONVERT_FILE "%%~fF"
    )
) else if exist "%TARGET%" (
    call :CONVERT_FILE "%TARGET%"
) else (
    echo [ERROR] Path nahi mila: "%TARGET%"
    pause
    exit /b 1
)

:SUMMARY
echo.
echo ============================================================
echo   Result: Total=%TOTAL%  Success=%SUCCESS%  Failed=%FAILED%
echo ============================================================
if %FAILED% gtr 0 (
    echo.
    echo [NOTE] Jo .cpv files convert nahi hui, unme CP Plus ka
    echo proprietary/encrypted header ho sakta hai jise FFmpeg
    echo direct read nahi kar pata. Unke liye:
    echo   1. "CP Plus Smart Player" / "KVMS Pro" me file khol kar
    echo      Export -> MP4 karein, YA
    echo   2. NVR Backup menu me file format "MP4" select karke nikaalein.
)
echo.
:END
pause
exit /b 0

:CONVERT_FILE
set /a TOTAL+=1
set "IN_FILE=%~1"
set "OUT_FILE=%~dpn1.mp4"

echo ------------------------------------------------------------
echo [%TOTAL%] Converting: "%~nx1"
echo          Output:     "%~n1.mp4"

:: Try 1: Auto-detect container
call :TRY_FFMPEG "" "%IN_FILE%" "%OUT_FILE%"
if !errorlevel! equ 0 goto :CONV_OK

:: Try 2: Dahua/CP Plus DHAV demuxer
call :TRY_FFMPEG "-f dhav" "%IN_FILE%" "%OUT_FILE%"
if !errorlevel! equ 0 goto :CONV_OK

:: Try 3: Raw H.264 stream
call :TRY_FFMPEG "-f h264" "%IN_FILE%" "%OUT_FILE%"
if !errorlevel! equ 0 goto :CONV_OK

:: Try 4: Raw HEVC (H.265) stream
call :TRY_FFMPEG "-f hevc" "%IN_FILE%" "%OUT_FILE%"
if !errorlevel! equ 0 goto :CONV_OK

echo [FAIL] FFmpeg is .cpv file ko read nahi kar paya: "%~nx1"
if exist "%OUT_FILE%" del /q "%OUT_FILE%" >nul 2>&1
set /a FAILED+=1
exit /b 1

:CONV_OK
echo [OK] Ready for VLC: "%OUT_FILE%"
set /a SUCCESS+=1
exit /b 0

:TRY_FFMPEG
set "DEMUX=%~1"
set "SRC=%~2"
set "DST=%~3"
if exist "%DST%" del /q "%DST%" >nul 2>&1

:: First try with audio (AAC 44.1kHz) + H.264 (yuv420p for 100% VLC compatibility)
"%FFMPEG%" -y -hide_banner -loglevel error -stats %DEMUX% -i "%SRC%" -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p -c:a aac -ar 44100 -movflags +faststart "%DST%"
if !errorlevel! equ 0 if exist "%DST%" (
    for %%S in ("%DST%") do if %%~zS gtr 1024 exit /b 0
)

:: Fallback without audio (-an) in case CCTV audio codec fails AAC conversion
if exist "%DST%" del /q "%DST%" >nul 2>&1
"%FFMPEG%" -y -hide_banner -loglevel error -stats %DEMUX% -i "%SRC%" -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p -an -movflags +faststart "%DST%"
if !errorlevel! equ 0 if exist "%DST%" (
    for %%S in ("%DST%") do if %%~zS gtr 1024 exit /b 0
)
exit /b 1
