@echo off
rem Removes the Bagwise hourly prices task and its files. The addon itself stays.
schtasks /Delete /F /TN "Bagwise hourly prices" >nul 2>&1
if exist "%LOCALAPPDATA%\Bagwise" rmdir /S /Q "%LOCALAPPDATA%\Bagwise"
echo Bagwise hourly prices removed. (The addon keeps working with its daily prices.)
pause
