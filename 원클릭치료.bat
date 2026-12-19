@echo off
rem PopupShield one-click: scan + fix recommended items + protect browsers + install real-time guard
setlocal
set "PS1=%~dp0PopupShield.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$a = ('-NoProfile -ExecutionPolicy Bypass -NoExit -File \"{0}\" -Mode All -Auto' -f $env:PS1); try { Start-Process powershell.exe -Verb RunAs -ErrorAction Stop -ArgumentList $a } catch { Start-Process powershell.exe -ArgumentList $a }"
endlocal
