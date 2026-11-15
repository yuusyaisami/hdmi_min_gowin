@echo off
rem Common settings. Edit OSS if you move the OSS CAD Suite folder.
rem (On Windows the suite has no wrappers: environment.bat must be called.)

set "OSS=C:\oss-cad-suite"

if exist "%OSS%\environment.bat" (
    call "%OSS%\environment.bat"
) else (
    set "PATH=%OSS%\bin;%OSS%\lib;%PATH%"
)
