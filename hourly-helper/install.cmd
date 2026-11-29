@echo off
rem =====================================================================
rem  Bagwise hourly prices - installer
rem  Copies BagwiseUpdate.ps1 to %LOCALAPPDATA%\Bagwise and creates a
rem  Windows scheduled task that runs it every hour (only while you're
rem  logged in to Windows). It downloads one price file from GitHub.
rem  Remove it any time with uninstall.cmd.
rem =====================================================================
setlocal
set "DEST=%LOCALAPPDATA%\Bagwise"
if not exist "%DEST%" mkdir "%DEST%"
copy /Y "%~dp0BagwiseUpdate.ps1" "%DEST%\BagwiseUpdate.ps1" >nul
if errorlevel 1 (
    echo Please extract the zip first: right-click the zip ^> Extract All, then run install.cmd from that folder.
    pause
    exit /b 1
)

echo Finding your WoW: Forever folder and downloading prices once...
powershell -NoProfile -ExecutionPolicy Bypass -File "%DEST%\BagwiseUpdate.ps1" -Setup

schtasks /Create /F /SC HOURLY /TN "Bagwise hourly prices" ^
  /TR "powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"%DEST%\BagwiseUpdate.ps1\"" >nul
if errorlevel 1 (
    echo Could not create the scheduled task.
    pause
    exit /b 1
)

echo.
echo Done! Bagwise prices now update every hour.
echo In game, type /reload (or log in again) to load new prices.
echo Log file: %DEST%\update.log
echo To remove: run uninstall.cmd
pause
