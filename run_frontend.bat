@echo off
setlocal
set "BACKEND_DIR=C:\Users\moham\OneDrive\Desktop\smart-fitness-backend"
set "FRONTEND_DIR=%~dp0"

echo [1/3] Checking Backend + Supabase on port 8000...
powershell -NoProfile -Command "try { $r = Invoke-RestMethod 'http://127.0.0.1:8000/health' -TimeoutSec 2; if ($r.success) { exit 0 } else { exit 1 } } catch { exit 1 }"
if errorlevel 1 (
    echo Starting Smart Fitness Backend + Supabase in background window...
    start "FitPro Backend + Supabase" /min cmd /k "cd /d "%BACKEND_DIR%" && venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000"
    powershell -NoProfile -Command "for ($i=0; $i -lt 20; $i++) { try { $r = Invoke-RestMethod 'http://127.0.0.1:8000/health' -TimeoutSec 1; if ($r.success) { Write-Host '[OK] Backend + Supabase ready!' ; break } } catch {}; Start-Sleep -Milliseconds 500 }"
) else (
    echo [OK] Backend + Supabase already running on port 8000.
)

echo [2/3] Launching Fit Pro Frontend at http://127.0.0.1:8080 ...
start "" "http://127.0.0.1:8080"

echo [3/3] Serving Web Build (keep this window open while using the app)...
where python >nul 2>nul
if %errorlevel%==0 (
    python -m http.server 8080 --bind 127.0.0.1 --directory "%FRONTEND_DIR%build\web"
) else (
    "C:\Users\moham\AppData\Local\Python\bin\python.exe" -m http.server 8080 --bind 127.0.0.1 --directory "%FRONTEND_DIR%build\web"
)
pause
