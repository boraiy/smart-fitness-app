@echo off
setlocal
rem Serves an existing release web build. Build it first with:
rem   flutter build web --release --dart-define=API_BASE_URL=https://your-backend.example.com
cd /d "%~dp0"
if not exist "build\web\index.html" (
    echo No web build found. Run: flutter build web --release --dart-define=API_BASE_URL=https://your-backend.example.com
    pause
    exit /b 1
)
echo Serving Forma AI at http://127.0.0.1:8080
start "" "http://127.0.0.1:8080"
python -m http.server 8080 --bind 127.0.0.1 --directory "build\web"
pause
