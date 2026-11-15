@echo off
rem Write a .fs to the Tang Nano 20K (SRAM: lost at power off).
rem   - double-click            : writes build\hdmi_min.fs
rem   - drag a .fs onto this bat: writes that file

call "%~dp0env.bat"

set "FS=%~1"
if "%FS%"=="" set "FS=%~dp0build\hdmi_min.fs"

echo Writing: %FS%
for %%F in ("%FS%") do echo File time: %%~tF  (Now: %DATE% %TIME%)
openFPGALoader -b tangnano20k "%FS%"
set "RC=%ERRORLEVEL%"

echo.
if not defined NOPAUSE pause
exit /b %RC%
