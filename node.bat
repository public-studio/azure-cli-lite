@echo off
setlocal DisableDelayedExpansion
for /f "usebackq delims=" %%I in (`powershell.exe -NoProfile -Command "Join-Path (Split-Path ([Environment]::GetEnvironmentVariable('TEMP','User'))) 'portable-tools'"`) do set "PORTABLE_ROOT=%%I"
if not defined PORTABLE_ROOT exit /b 1
if exist "%PORTABLE_ROOT%\runtime\.ready" if exist "%PORTABLE_ROOT%\runtime\node\node.exe" if exist "%PORTABLE_ROOT%\node.bat" if exist "%PORTABLE_ROOT%\npm.bat" if exist "%PORTABLE_ROOT%\npx.bat" if exist "%PORTABLE_ROOT%\az.bat" goto :ready
set "PORTABLE_SETUP=%~dp0start-az.ps1"
if exist "%PORTABLE_SETUP%" goto :setup
set "PORTABLE_SETUP=%TEMP%\azure-cli-lite-portable-setup.ps1"
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue';[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12;Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/start-az.ps1?portable=1' -OutFile $env:PORTABLE_SETUP"
if errorlevel 1 exit /b %errorlevel%
:setup
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PORTABLE_SETUP%" -Portable
if errorlevel 1 exit /b %errorlevel%
:ready
if "%~1"=="" exit /b 0
"%PORTABLE_ROOT%\node.bat" %*
