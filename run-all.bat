@echo off
REM ShipMatch AI - Run Backend + Flutter Frontend

echo Starting ShipMatch AI (Backend + Flutter Web)...
echo.

set ROOT_DIR=%cd%

REM Start Backend in new terminal
echo Opening Backend Terminal...
start cmd /k "cd %ROOT_DIR%\backend && npm run dev"

REM Wait for backend to start
timeout /t 3 /nobreak

REM Start Flutter Web in new terminal
echo Opening Flutter Web Terminal...
start cmd /k "cd %ROOT_DIR%\flutter_frontend && flutter run -d chrome"

echo.
echo Services started!
echo - Backend: http://localhost:3000
echo - Frontend: Will open in Chrome automatically
echo.
pause
