@echo off
setlocal
cd /d "%~dp0"

if not exist "%~dp0logs" mkdir "%~dp0logs"

set "PY_CMD=python"
where py >nul 2>nul
if %errorlevel%==0 set "PY_CMD=py"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$existing = Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'python|py\.exe' -and $_.CommandLine -like '*app.py*' };" ^
  "if ($existing) { Write-Host 'ELFORGE Energy Monitoring System is already running.'; exit 0 };" ^
  "Start-Process -FilePath '%PY_CMD%' -ArgumentList 'app.py' -WorkingDirectory '%~dp0' -WindowStyle Hidden -RedirectStandardOutput '%~dp0logs\app.log' -RedirectStandardError '%~dp0logs\app_err.log';" ^
  "Write-Host 'ELFORGE Energy Monitoring System started in headless mode. Logs: logs\app.log'"

endlocal
