@echo off
rem =====================================================================
rem  FLAG hourly prices - installer
rem  Copies FLAGUpdate.ps1 to %LOCALAPPDATA%\FLAG and creates a
rem  Windows scheduled task that runs it every hour (only while you're
rem  logged in to Windows). It downloads one price file from GitHub.
rem  Remove it any time with uninstall.cmd.
rem =====================================================================
setlocal
set "DEST=%LOCALAPPDATA%\FLAG"
if not exist "%DEST%" mkdir "%DEST%"
copy /Y "%~dp0FLAGUpdate.ps1" "%DEST%\FLAGUpdate.ps1" >nul
if errorlevel 1 (
    echo Please extract the zip first: right-click the zip ^> Extract All, then run install.cmd from that folder.
    pause
    exit /b 1
)

echo Finding your WoW: Forever folder and downloading prices once...
powershell -NoProfile -ExecutionPolicy Bypass -File "%DEST%\FLAGUpdate.ps1" -Setup

schtasks /Create /F /SC HOURLY /TN "FLAG hourly prices" ^
  /TR "powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"%DEST%\FLAGUpdate.ps1\"" >nul
if errorlevel 1 (
    echo Could not create the scheduled task.
    pause
    exit /b 1
)

echo.
echo Done! FLAG prices now update every hour.
echo In game, type /reload (or log in again) to load new prices.
echo Log file: %DEST%\update.log
echo To remove: run uninstall.cmd
pause
