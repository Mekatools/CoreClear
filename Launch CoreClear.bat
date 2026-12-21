@echo off
setlocal

set "UI_SCRIPT=%~dp0src\CoreClear.UI.ps1"

if not exist "%UI_SCRIPT%" (
    echo.
    echo CoreClear could not find "src\CoreClear.UI.ps1".
    echo Please extract the entire ZIP archive before double-clicking Launch CoreClear.bat.
    echo.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%UI_SCRIPT%" %*

if errorlevel 1 (
    echo.
    echo CoreClear exited with an error (code %errorlevel%).
    echo Try running PowerShell and executing: .\src\CoreClear.UI.ps1 -Preview
    echo.
    pause
    exit /b %errorlevel%
)

exit /b 0
