@echo off
rem Unreal Gold materials for Windows: makes the normal maps (NabNrm_*.u) from your own Unreal Gold with OldUnreal's 227.
rem   Double-click: asks for your Unreal Gold folder.   Or drop that folder onto this file.
rem   Make materials.bat "<Unreal folder>" [install^|noinstall]   (no questions; install also copies them into the game's System)
setlocal EnableExtensions
set "HERE=%~dp0"
set "GAME=%~1"
set "MODE=%~2"
set "ASK=1"
if not "%MODE%"=="" set "ASK=0"
if "%GAME%"=="" if exist "%HERE%..\System\UnrealShare.u" set "GAME=%HERE%.."
if "%GAME%"=="" (
  echo Your Unreal Gold folder, the one with System, Maps and Textures ^(for example C:\OldUnreal\Unreal^):
  set /p "GAME=> "
)
if "%GAME%"=="" goto :eof
"%HERE%python\python.exe" -I "%HERE%tools\make_materials.py" --game "%GAME%" --out "%HERE%Output"
if errorlevel 1 (
  echo.
  echo The materials were not made: see the message above.
  if "%ASK%"=="1" pause
  exit /b 1
)
echo.
echo Made: "%HERE%Output\System" - for the Android app, copy its files into the System folder of the app's data folder.
if /i "%MODE%"=="install" goto install
if /i "%MODE%"=="noinstall" goto done
choice /c YN /m "Also copy them into %GAME%\System (for Unreal Gold on this PC)"
if errorlevel 2 goto done
:install
copy /y "%HERE%Output\System\*.*" "%GAME%\System\" >nul && echo Copied into "%GAME%\System".
:done
if "%ASK%"=="1" pause
