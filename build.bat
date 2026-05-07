@echo off
setlocal enabledelayedexpansion

echo ====================================================
echo Building Hotspot Bridge (Telemetry Edition)
echo ====================================================

:: 1. Initialize MSVC Environment if not already active
where cl >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo [*] MSVC not detected. Initializing vcvars64.bat...
    
    call vcvars64.bat >nul 2>nul
    
    if %ERRORLEVEL% neq 0 (
        call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul 2>nul
    )
)

:: 2. Prepare Output Directory
echo [*] Preparing output directory...
if not exist out mkdir out

:: 3. Compile Resources
echo [*] Compiling resource files (.rc to .res)...
rc /nologo hotspotON.rc
rc /nologo hotspotOFF.rc

:: 4. Compile Hotspot ON
echo.
echo [*] Compiling hotspotOn.exe...
set "t0=!time: =0!"
cl /nologo /O2 /Ot /MT /EHsc /std:c++latest /Oi /GL /Fo"out\\" hotspotON.cpp hotspotON.res /link /LTCG /MANIFEST:EMBED /SUBSYSTEM:WINDOWS /ENTRY:WinMainCRTStartup /DYNAMICBASE /NXCOMPAT /OPT:REF /OPT:ICF WindowsApp.lib RuntimeObject.lib /OUT:out\hotspotOn.exe
set "t1=!time: =0!"

:: 5. Compile Hotspot OFF
echo.
echo [*] Compiling hotspotOff.exe...
set "t2=!time: =0!"
cl /nologo /O2 /Ot /MT /EHsc /std:c++latest /Oi /GL /Fo"out\\" hotspotOFF.cpp hotspotOFF.res /link /LTCG /MANIFEST:EMBED /SUBSYSTEM:WINDOWS /ENTRY:WinMainCRTStartup /DYNAMICBASE /NXCOMPAT /OPT:REF /OPT:ICF WindowsApp.lib RuntimeObject.lib /OUT:out\hotspotOff.exe
set "t3=!time: =0!"

:: 6. Telemetry Dashboard
echo.
echo ====================================================
echo                 BUILD METRICS REPORT
echo ====================================================
call :GetMetrics "out\hotspotON.obj" "out\hotspotOn.exe" !t0! !t1!
echo.
call :GetMetrics "out\hotspotOFF.obj" "out\hotspotOff.exe" !t2! !t3!
echo ====================================================
pause
exit /b

:: ====================================================
:: Subroutine: Calculate and Print Build Metrics
:: ====================================================
:GetMetrics
set "objFile=%~1"
set "exeFile=%~2"
set "tStart=%~3"
set "tEnd=%~4"

:: --- Extract File Sizes ---
for %%A in ("%objFile%") do set "objSize=%%~zA"
set /a "objSizeMB=objSize / 1048576"
set /a "objSizeKB=objSize / 1024"

for %%A in ("%exeFile%") do set "exeSize=%%~zA"
set /a "exeSizeKB=exeSize / 1024"

:: --- Calculate Execution Time ---
:: Prevents octal errors by prepending 1 and subtracting 100
set /a "h1=1%tStart:~0,2%-100", "m1=1%tStart:~3,2%-100", "s1=1%tStart:~6,2%-100", "c1=1%tStart:~9,2%-100"
set /a "h2=1%tEnd:~0,2%-100", "m2=1%tEnd:~3,2%-100", "s2=1%tEnd:~6,2%-100", "c2=1%tEnd:~9,2%-100"

:: Convert to hundredths of a second
set /a "ms1=h1*360000 + m1*6000 + s1*100 + c1"
set /a "ms2=h2*360000 + m2*6000 + s2*100 + c2"
set /a "diff=ms2-ms1"

:: Handle midnight rollover
if %diff% lss 0 set /a "diff=diff+8640000"

set /a "diffSec=diff/100", "diffC=diff%%100"

echo [%~n2]
echo   Compile Time : %diffSec%.%diffC% seconds
echo   OBJ Resource : %objSizeMB% MB (%objSizeKB% KB)
echo   EXE Payload  : %exeSizeKB% KB
echo   Output Path  : %CD%\%~2
exit /b