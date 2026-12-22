@echo off
setlocal
rem Local development helper. Production builds use the live HTTPS backend:
rem   set API_BASE_URL=https://your-backend.example.com
if "%API_BASE_URL%"=="" set "API_BASE_URL=https://smart-fitness-backend.example.com"
cd /d "%~dp0"
echo Running Forma AI against %API_BASE_URL%
echo Tip: you can also change the server inside the app (Server URL).
flutter run -d edge --web-port 8080 --dart-define=API_BASE_URL=%API_BASE_URL% %*
pause
