@echo off
rem AZL_PORTABLE_LAUNCHER
setlocal DisableDelayedExpansion
for /f "usebackq delims=" %%I in (`powershell.exe -NoProfile -Command "Join-Path (Split-Path ([Environment]::GetEnvironmentVariable('TEMP','User'))) 'portable-tools'"`) do set "PORTABLE_ROOT=%%I"
if not defined PORTABLE_ROOT exit /b 1
if exist "%PORTABLE_ROOT%\runtime\.ready" if exist "%PORTABLE_ROOT%\runtime\node\node.exe" if exist "%PORTABLE_ROOT%\runtime\app\az.mjs" if exist "%PORTABLE_ROOT%\node.bat" if exist "%PORTABLE_ROOT%\npm.bat" if exist "%PORTABLE_ROOT%\npx.bat" goto :ready
if not "%~1"=="" goto :setup
powershell.exe -NoProfile -Command "Write-Host (-join [char[]](65,122,117,114,101,32,67,76,73,32,76,105,116,101,32,12398,36215,21205,28310,20633,20013,46,46,46))"

:setup
set "PORTABLE_SETUP=%~dp0start-az.ps1"
if exist "%PORTABLE_SETUP%" goto :run_setup
set "PORTABLE_SETUP=%TEMP%\azure-cli-lite-portable-setup.ps1"
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue';[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12;Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/start-az.ps1?portable=az' -OutFile $env:PORTABLE_SETUP"
if errorlevel 1 exit /b %errorlevel%
:run_setup
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PORTABLE_SETUP%" -Portable >nul
if errorlevel 1 exit /b %errorlevel%

:ready
if /i "%~f0"=="%PORTABLE_ROOT%\az.bat" goto :run
fc /b "%~f0" "%PORTABLE_ROOT%\az.bat" >nul 2>&1
if not errorlevel 1 goto :run
copy /y "%~f0" "%PORTABLE_ROOT%\az.bat" >nul
if errorlevel 1 exit /b %errorlevel%

:run
set "PATH=%PORTABLE_ROOT%;%PORTABLE_ROOT%\runtime\node;%PATH%"
if "%~1"=="" goto :shell
"%PORTABLE_ROOT%\runtime\node\node.exe" "%PORTABLE_ROOT%\runtime\app\az.mjs" %*
exit /b %errorlevel%

:shell
powershell.exe -NoProfile -Command "Write-Host (-join [char[]](65,122,117,114,101,32,67,76,73,32,76,105,116,101,32,12364,21033,29992,12391,12365,12414,12377,12290))"
powershell.exe -NoProfile -Command "Write-Host (-join [char[]](21033,29992,21487,33021,12394,12467,12510,12531,12489,65306,97,122,12289,110,111,100,101,12289,110,112,109,12289,110,112,120))"
"%ComSpec%" /d /k
exit /b %errorlevel%
