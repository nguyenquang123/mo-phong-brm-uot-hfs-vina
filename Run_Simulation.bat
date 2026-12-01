@echo off
chcp 65001 >nul
title HFS VINA - BRM UOT 3D Simulation (Local Wi-Fi Server)
cd /d "%~dp0"
echo =================================================================
echo   HFS VINA - INNOVATION TEAM
echo   BRM UOT Assembly 3D Simulation (Local Wi-Fi / LAN Server)
echo =================================================================
echo.

for /f "usebackq delims=" %%i in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$up = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Virtual|Loopback|VPN|Hyper-V|Bluetooth' } | Select-Object -ExpandProperty Name); $ip = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and ($up.Count -eq 0 -or $up -contains $_.InterfaceAlias) } | Sort-Object { if ($_.InterfaceAlias -like 'Wi-Fi*') { 0 } else { 1 } } | Select-Object -First 1 -ExpandProperty IPAddress; if ($ip) { $ip } else { 'localhost' }"`) do set WIFI_IP=%%i

set URL_WIFI=http://%WIFI_IP%:8080/simulation.html?mode=new

rem Khoi dong lai neu dang co lan_server.ps1 phien ban cu hoac khoi dong moi
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { $r = Invoke-RestMethod 'http://127.0.0.1:8080/api/lan-info' -TimeoutSec 2; if ($r.urlNew) { exit 0 } } catch {}; $old = Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*lan_server.ps1*' }; if ($old) { $old | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Start-Sleep -Milliseconds 400 }; exit 1"
if %errorlevel% equ 0 (
    echo [OK] Server Wi-Fi / LAN da san sang!
    echo      Mac dinh Xe Moi : %URL_WIFI%
    echo      Link So sanh 3D : http://%WIFI_IP%:8080/simulation.html?mode=compare
    echo      Link Trang tong : http://%WIFI_IP%:8080/index.html
    powershell -NoProfile -Command "Set-Clipboard -Value '%URL_WIFI%'" >nul 2>&1
    echo      (Da tu dong copy Link Xe Moi vao Clipboard!)
    start "" "%URL_WIFI%"
    echo.
    pause
    goto :eof
)

start "" /b cmd /c "timeout /t 2 >nul & start "" "%URL_WIFI%""
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lan_server.ps1" -Port 8080 -CopyLink
pause
