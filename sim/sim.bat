@echo off
rem Simulate video_core: decode the TMDS words back to pixels and check them.
rem Takes about 2 minutes (3 frames of 1650x750 clocks).
rem Folder layout:  hdmi_min\*.v   and   hdmi_min\sim\sim.bat, tb_video_core.v

set "OSS=C:\Users\macar\Downloads\oss-cad-suite-windows-x64-20261105\oss-cad-suite"
set "PATH=%OSS%\bin;%OSS%\lib;%PATH%"

cd /d "%~dp0.."

iverilog -o sim\core.vvp timing_720p.v tmds_encoder.v video_core.v sim\tb_video_core.v
if errorlevel 1 (echo iverilog failed & pause & exit /b 1)

vvp sim\core.vvp
pause
