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
if errorlevel 1 (
    echo.
    echo Setup did NOT finish - see the message above. Nothing was scheduled.
    pause
    exit /b 1
)

rem A tiny launcher runs the update with no window at all (no flash over the game)
> "%DEST%\FLAGRun.vbs" echo CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -File ""%DEST%\FLAGUpdate.ps1""", 0, False

rem Every hour, also on laptop battery; catches up after sleep
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$a = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument '\"%DEST%\FLAGRun.vbs\"';" ^
  "$t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 20);" ^
  "$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10);" ^
  "Register-ScheduledTask -TaskName 'FLAG hourly prices' -Action $a -Trigger $t -Settings $s -Force | Out-Null"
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
