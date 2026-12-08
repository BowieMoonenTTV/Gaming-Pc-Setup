@echo off
setlocal DisableDelayedExpansion
title Gaming PC Setup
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
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($text -split '(?m)^:SETUP_GUI\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\r?$',2; & ([scriptblock]::Create($parts[1]))"
set "SETUP_RESULT=%ERRORLEVEL%"
echo(
pause
exit /b %SETUP_RESULT%
