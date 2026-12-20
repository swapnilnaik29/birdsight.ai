@echo off
title birdsight.ai Stopper
echo ===================================================
echo   birdsight.ai - Stopping All Services
echo ===================================================
echo.

cd /d "%~dp0"

echo [1/2] Stopping LocalStack, Backend API, and ML Workers...
docker compose --profile full down

echo [2/2] Closing React Web App terminal window (if open)...
taskkill /FI "WINDOWTITLE eq birdsight.ai Web App*" /T /F >nul 2>&1

echo.
echo All birdsight.ai services have been stopped.
echo.
pause
