@echo off
rem Upload the web folder to Cloudflare Pages.
rem First run opens a browser for Cloudflare login (you log in yourself).
rem Usage: tools\deploy_site.bat [project-name]   (default: popupshield)
setlocal
set PROJECT=%1
if "%PROJECT%"=="" set PROJECT=popupshield
cd /d "%~dp0.."
where npx >nul 2>nul || (echo Node.js is required: https://nodejs.org & exit /b 1)
findstr /c:"SITE_DOMAIN" web\robots.txt >nul && echo [warn] Domain not set yet. Run tools\configure_site.ps1 -Domain your.domain first.
call npx --yes wrangler@4 pages deploy web --project-name %PROJECT% --branch main --commit-dirty=true
endlocal
