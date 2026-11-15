@echo off
setlocal enabledelayedexpansion
rem Build src\*.v into build\hdmi_min.fs  (yosys -> nextpnr-himbaechel -> gowin_pack)
rem Run from VS Code: Ctrl+Shift+B   or double-click this file.

cd /d "%~dp0"
call "%~dp0env.bat"

for %%T in (yosys nextpnr-himbaechel gowin_pack) do (
    where %%T >nul 2>nul
    if errorlevel 1 (
        echo [ERROR] %%T was not found. Check OSS in env.bat.
        if /i "%%T"=="gowin_pack" echo         gowin_pack comes from Apicula. If it is missing: pip install apycula
        if not defined NOPAUSE pause
        exit /b 1
    )
)

if not exist build mkdir build

set "FILES="
for %%f in (src\*.v) do set "FILES=!FILES! src/%%~nxf"

echo [1/3] yosys: synthesis
yosys -q -l build/yosys.log -p "read_verilog !FILES!; synth_gowin -top top -family gw2a -json build/top.json"
if errorlevel 1 (
    echo [ERROR] yosys failed. See build\yosys.log
    if not defined NOPAUSE pause
    exit /b 1
)

echo [2/3] nextpnr: place and route
nextpnr-himbaechel --json build/top.json --write build/pnr.json --device GW2AR-LV18QN88C8/I7 --vopt family=GW2A-18C --vopt cst=constraints/hdmi_min_oss.cst --freq 74.25 --log build/nextpnr.log
if errorlevel 1 (
    echo [ERROR] nextpnr failed. See build\nextpnr.log
    if not defined NOPAUSE pause
    exit /b 1
)

echo [3/3] gowin_pack: bitstream
gowin_pack -d GW2A-18C -o build/hdmi_min.fs build/pnr.json
if errorlevel 1 (
    echo [ERROR] gowin_pack failed.
    if not defined NOPAUSE pause
    exit /b 1
)

echo.
echo OK: build\hdmi_min.fs
if not defined NOPAUSE pause
exit /b 0
