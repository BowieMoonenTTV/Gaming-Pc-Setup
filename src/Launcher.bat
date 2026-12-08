@echo off
setlocal DisableDelayedExpansion
title PC Ready Kit
set "GAMING_PC_SETUP_FILE=%~f0"
set "GAMING_PC_SETUP_DIR="
set "GAMING_PC_SETUP_MODE="
set "GAMING_PC_STARTED_BY="
set "GAMING_PC_UNDO_PATH="
set "GAMING_PC_UNDO_DIGEST="
set "GAMING_PC_TWEAKS="
set "GAMING_PC_SELECTED_DRIVERS="
set "GAMING_PC_SELECTED_APPS="
set "SETUP_POWERSHELL=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if /i "%~1"=="/console" goto console
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Sta -WindowStyle Hidden -Command "$bytes=[IO.File]::ReadAllBytes($env:GAMING_PC_SETUP_FILE); $text=[Text.Encoding]::ASCII.GetString($bytes); $gui=($text -split '(?m)^:SETUP_GUI\r?$',2)[1] -split '(?m)^:WINDOW_SOURCE\r?$',2; $sha=[Security.Cryptography.SHA256]::Create(); & ([scriptblock]::Create($gui[0])) $gui[1] ([Convert]::ToBase64String($sha.ComputeHash($bytes)))"
exit /b %ERRORLEVEL%
:console
if /i "%~2"=="help" goto consolehelp
if /i "%~2"=="/?" goto consolehelp
if /i "%~2"=="-h" goto consolehelp
if /i "%~2"=="--help" goto consolehelp
set "GAMING_PC_SETUP_MODE=hardware"
if not "%~2"=="" set "GAMING_PC_SETUP_MODE=%~2"
set "GAMING_PC_KNOWN="
if /i "%GAMING_PC_SETUP_MODE%"=="hardware" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="full" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="apps" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="utilities" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="hardware-vlc" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="drivers" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="install-drivers" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="repair" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="overview" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="preview" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="privacy" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="hwinfo" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="undo" set "GAMING_PC_KNOWN=1"
if not defined GAMING_PC_KNOWN goto consolebad
echo PC Ready Kit console mode: %GAMING_PC_SETUP_MODE%
echo Set up. Tune up. Game on.
echo by COGI Industries
echo Gaming PC setup and repair for Windows
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($text -split '(?m)^:SETUP_GUI\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\r?$',2; & ([scriptblock]::Create($parts[1]))"
set "SETUP_RESULT=%ERRORLEVEL%"
echo(
pause
exit /b %SETUP_RESULT%
:consolebad
echo Unknown console mode: "%GAMING_PC_SETUP_MODE%"
echo Run: "%~nx0" /console help
echo(
pause
exit /b 1
:consolehelp
echo PC Ready Kit text mode.
echo Set up. Tune up. Game on.
echo by COGI Industries
echo Gaming PC setup and repair for Windows
echo.
echo Default: hardware
echo A hardware scan is read-only. It does not change Windows, and it does not open Windows Update or Notepad.
echo.
echo Usage:
echo   %~nx0 /console
echo   %~nx0 /console hardware
echo   %~nx0 /console full
echo   %~nx0 /console preview
echo   %~nx0 /console drivers
echo   %~nx0 /console repair
echo   %~nx0 /console privacy
echo   %~nx0 /console utilities
echo   %~nx0 /console hardware-vlc
echo   %~nx0 /console overview
echo   %~nx0 /console hwinfo
echo   %~nx0 /console apps
echo   %~nx0 /console undo
echo   %~nx0 /console install-drivers
echo.
echo /console full runs Full PC setup, then opens Windows Update settings and the report in Notepad.
echo Other console modes print the report path and wait.
echo Modes that change the PC need administrator approval.
echo Choose apps from the window when you can. Console app installs read GAMING_PC_SELECTED_APPS.
echo Console driver installs read GAMING_PC_SELECTED_DRIVERS.
echo(
pause
exit /b 0
