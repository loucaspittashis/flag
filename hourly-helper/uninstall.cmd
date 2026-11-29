@echo off
rem Removes the FLAG hourly prices task and its files. The addon itself stays.
schtasks /Delete /F /TN "FLAG hourly prices" >nul 2>&1
if exist "%LOCALAPPDATA%\FLAG" rmdir /S /Q "%LOCALAPPDATA%\FLAG"
echo FLAG hourly prices removed. (The addon keeps working with its daily prices.)
pause
