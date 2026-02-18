@echo off
chcp 65001 >nul
title Forensic traces cleanup

cd /d "%~dp0"

echo.
echo ========================================
echo   FORENSIC TRACES CLEANUP
echo ========================================
echo.
echo By default: REAL execution.
echo To simulate without changes: %~nx0 --simulation
echo.

:: Check admin rights
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [WARNING] No administrator rights. Launching elevation...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

if /i "%~1"=="--simulation" (
    powershell -ExecutionPolicy Bypass -File "%~dp0ForensicClean.ps1" -Simulation
) else (
    powershell -ExecutionPolicy Bypass -File "%~dp0ForensicClean.ps1"
)

echo.
pause
