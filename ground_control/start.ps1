$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$VenvPython = Join-Path $ProjectRoot '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $VenvPython)) { throw 'Run .\setup.ps1 first.' }
if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot 'config.toml'))) {
    throw 'Create ground_control/config.toml from config.example.toml and set the MySQL password.'
}
& $VenvPython (Join-Path $ProjectRoot 'server.py')
