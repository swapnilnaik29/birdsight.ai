@echo off
title birdsight.ai Launcher
echo ===================================================
echo   birdsight.ai - Starting LocalStack, API & Web App
echo ===================================================
echo.

cd /d "%~dp0"

if not exist ".env" (
    echo [!] Root .env not found. Copying from .env.example...
    copy /Y ".env.example" ".env" >nul
    echo [!] Please edit .env to set AWS_MODE=localstack and LOCALSTACK_AUTH_TOKEN if needed.
)

if not exist "app\.env" (
    if exist "app\.env.example" (
        copy /Y "app\.env.example" "app\.env" >nul
    )
)

echo [1/3] Starting LocalStack, Backend API, Image Worker & Audio Worker...
docker compose --profile full up -d
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Docker Compose failed. Make sure Docker Desktop is running.
    pause
    exit /b 1
)

echo [2/3] Starting React Web App in a new window...
start "birdsight.ai Web App" cmd /k "cd /d %~dp0web_app && npm.cmd run dev"

echo [3/3] Everything is starting up!
echo.
echo   Backend API:   http://localhost:8000
echo   API Docs:      http://localhost:8000/docs
echo   LocalStack:    http://localhost:4566
echo   Web App:       http://localhost:5173
echo.
echo   To run the Flutter mobile app with your app\.env URL:
echo     cd app
echo     flutter run --dart-define-from-file=.env
echo.
echo   Check container status anytime with:
echo     docker ps
echo.
pause
