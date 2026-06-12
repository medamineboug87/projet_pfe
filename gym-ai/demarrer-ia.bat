@echo off
cd /d "%~dp0"
echo Demarrage du microservice IA Smart Gym (port 5001)...
echo.
"%~dp0venv\Scripts\python.exe" -m uvicorn app:app --reload --host 0.0.0.0 --port 5001
pause
