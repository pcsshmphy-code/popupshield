@echo off
rem Build a single-file PopupShield.exe (engine PopupShield.ps1 embedded as a resource).
rem Uses the C# compiler that ships with .NET Framework 4.x - no SDK needed.
setlocal
cd /d "%~dp0"
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" ( echo csc.exe not found & exit /b 1 )
set "SMA="
for /f "delims=" %%F in ('dir /s /b "%WINDIR%\Microsoft.NET\assembly\GAC_MSIL\System.Management.Automation\System.Management.Automation.dll" 2^>nul') do set "SMA=%%F"
if not defined SMA ( echo System.Management.Automation.dll not found - Windows PowerShell 5.1 is required & exit /b 1 )
if not exist bin mkdir bin
del /q bin\*.ps1 bin\*.txt 2>nul
"%CSC%" /nologo /target:winexe /optimize+ /codepage:65001 /out:bin\PopupShield.exe ^
  /win32manifest:app.manifest /win32icon:app.ico ^
  /resource:..\PopupShield.ps1,PopupShield.Engine.ps1 ^
  /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Web.Extensions.dll /r:"%SMA%" ^
  src\*.cs
if errorlevel 1 ( echo BUILD FAILED & exit /b 1 )
echo BUILD OK: %~dp0bin\PopupShield.exe
endlocal
