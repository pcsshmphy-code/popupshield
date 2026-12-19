@echo off
rem PopupShield launcher - runs the menu with administrator rights (falls back to normal rights if UAC is declined)
setlocal
set "PS1=%~dp0PopupShield.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { Start-Process powershell.exe -Verb RunAs -ErrorAction Stop -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File \"{0}\"' -f $env:PS1) } catch { & $env:PS1 }"
endlocal
