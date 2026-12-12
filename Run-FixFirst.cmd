@echo off
setlocal
cd /d "%~dp0"
if errorlevel 1 exit /b 1

if not exist "backend\.venv\Scripts\python.exe" (
    uv sync --directory backend --locked
    if errorlevel 1 goto failed
)

if /i "%~1"=="--rebuild" goto build
if exist "frontend\build\web\index.html" goto serve

:build
set "FIXFIRST_FLUTTER=%LOCALAPPDATA%\FixFirstFlutterSDK\bin\flutter.bat"
if not exist "%FIXFIRST_FLUTTER%" set "FIXFIRST_FLUTTER=flutter"
if exist ".env" for /f "tokens=1,* delims==" %%A in ('findstr /b /l /c:"SUPABASE_URL=" /c:"SUPABASE_PUBLISHABLE_KEY=" ".env"') do set "%%A=%%B"
pushd frontend
call "%FIXFIRST_FLUTTER%" pub get --enforce-lockfile
if errorlevel 1 (
    popd
    goto failed
)
call "%FIXFIRST_FLUTTER%" build web --no-pub --no-web-resources-cdn "--dart-define=SUPABASE_URL=%SUPABASE_URL%" "--dart-define=SUPABASE_PUBLISHABLE_KEY=%SUPABASE_PUBLISHABLE_KEY%"
if errorlevel 1 (
    popd
    goto failed
)
popd

:serve
"backend\.venv\Scripts\python.exe" backend\run_local.py
if errorlevel 1 goto failed
exit /b 0

:failed
echo FixFirst could not start. Check the error above.
pause
exit /b 1
