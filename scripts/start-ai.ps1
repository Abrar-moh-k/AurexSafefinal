$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root 'python/chatbot_ai')
if (-not (Test-Path '.venv')) { python -m venv .venv }
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
$env:PYTHON_SERVICE_KEY = if ($env:PYTHON_SERVICE_KEY) { $env:PYTHON_SERVICE_KEY } else { 'dev-aurexsafe-service-key' }
$env:AI_MOCK_MODE = if ($env:AI_MOCK_MODE) { $env:AI_MOCK_MODE } else { 'true' }
python -m uvicorn app:app --host 0.0.0.0 --port 8010 --reload
