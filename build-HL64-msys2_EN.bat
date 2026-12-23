@echo off
chcp 65001 > nul
title MSYS2 UCRT64 Script Runner (%~n0)

rem Automatically searches for the .sh file with the same name as this .bat file
set "SCRIPT_NAME=%~n0.sh"

echo ==================================================================
echo   Starting MSYS2 UCRT64 environment for: %SCRIPT_NAME%
echo ==================================================================
echo.

C:\msys64\msys2_shell.cmd -ucrt64 -defterm -no-start -where "%~dp0" -c "bash -i -l -c './%SCRIPT_NAME%'; echo ''; read -p 'Press ENTER to close...'"
