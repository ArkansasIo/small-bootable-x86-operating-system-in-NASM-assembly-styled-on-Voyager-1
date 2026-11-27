$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$VenvPython = Join-Path $ProjectRoot '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $VenvPython)) { throw 'Run .\setup.ps1 first.' }
& $VenvPython (Join-Path $ProjectRoot 'init_db.py')
if ($LASTEXITCODE -ne 0) { throw 'Database initialization failed.' }
