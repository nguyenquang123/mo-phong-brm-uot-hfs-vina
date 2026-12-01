@echo off
chcp 65001 >nul
title Mo cong TCP 8080 tren Windows Firewall cho Local Wi-Fi / LAN
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Dang yeu cau quyen Administrator de mo cong TCP 8080 cho mang Wi-Fi/LAN...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    goto :eof
)

echo =================================================================
echo   MO TUONG LUA WINDOWS FIREWALL - CONG TCP 8080 (LOCAL WI-FI)
echo =================================================================
echo.
netsh advfirewall firewall delete rule name="BRM UOT LAN Web Server (TCP 8080)" >nul 2>&1
netsh advfirewall firewall add rule name="BRM UOT LAN Web Server (TCP 8080)" dir=in action=allow protocol=TCP localport=8080 profile=any
if %errorlevel% equ 0 (
    echo.
    echo [THANH CONG] Da mo cong TCP 8080 cho cac may va dien thoai cung Local Wi-Fi!
    echo Luu y: Neu mang cong ty bat Group Policy chặn LocalFirewallRules,
    echo hay kiem tra them bang may khac hoac nho IT cho phep Inbound TCP 8080.
) else (
    echo.
    echo [LOI] Khong the them rule Firewall (co the bi gioi han boi chinh sach IT / GPO).
    echo Vui long lien he IT de mo Inbound TCP 8080 tren may %COMPUTERNAME%.
)
echo.
pause
