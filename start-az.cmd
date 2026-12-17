@echo off
setlocal
set "AZL_ROOT=%TEMP%\azure-cli-lite"
set "AZL_SCRIPT=%AZL_ROOT%\start-az.ps1"
set "AZL_DOWNLOAD=%AZL_SCRIPT%.download"

if not exist "%AZL_ROOT%\" mkdir "%AZL_ROOT%" >nul 2>&1
if not exist "%AZL_ROOT%\" goto :bootstrap_failed
if not exist "%AZL_SCRIPT%" goto :download_script
for %%I in ("%AZL_SCRIPT%") do if %%~zI LEQ 0 goto :download_script
goto :run_script

:download_script
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue';[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12;try{Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/public-studio/azure-cli-lite/main/start-az.ps1?v=60b4dc7d' -OutFile $env:AZL_DOWNLOAD;if(-not(Test-Path -LiteralPath $env:AZL_DOWNLOAD)-or(Get-Item -LiteralPath $env:AZL_DOWNLOAD).Length -eq 0){throw 'Downloaded PowerShell script is empty.'};Move-Item -LiteralPath $env:AZL_DOWNLOAD -Destination $env:AZL_SCRIPT -Force|Out-Null}catch{[Console]::Error.WriteLine($_.Exception.Message);exit 1}"
if errorlevel 1 goto :bootstrap_failed

:run_script
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%AZL_SCRIPT%"
if errorlevel 1 goto :bootstrap_failed
goto :done

:bootstrap_failed
echo.
echo Failed to start azure-cli-lite. See the error above.
pause

:done
endlocal