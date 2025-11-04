@echo off
chcp 65001 >nul
echo ========================================
echo 클립보드 모니터링 시작
echo ========================================
echo.
echo 어떤 프로그램이 클립보드에 텍스트를 복사하는지 추적합니다.
echo 종료하려면 Ctrl+C를 누르세요.
echo.

powershell.exe -ExecutionPolicy Bypass -NoProfile -Command "& {[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $PSDefaultParameterValues['*:Encoding'] = 'utf8'; $content = [System.IO.File]::ReadAllText('%~dp0clipboard_monitor_advanced.ps1', [System.Text.Encoding]::UTF8); Invoke-Expression $content}"

pause

