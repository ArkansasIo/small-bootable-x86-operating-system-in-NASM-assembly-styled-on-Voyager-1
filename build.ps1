param(
    [string]$SequencePath = 'sequences/BOOT_DIAGNOSTICS.seq'
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

$Nasm = Get-Command nasm -ErrorAction SilentlyContinue
if (-not $Nasm) { throw 'NASM was not found in PATH. Install NASM, then reopen PowerShell.' }
$Python = Get-Command python -ErrorAction SilentlyContinue
if (-not $Python) { throw 'Python was not found in PATH. Install Python 3, then reopen PowerShell.' }

New-Item -ItemType Directory -Force build | Out-Null
$ResolvedSequence = Resolve-Path -LiteralPath $SequencePath -ErrorAction Stop
& $Python.Source tools/assemble_sequence.py $ResolvedSequence.Path build/boot_diagnostics.inc
if ($LASTEXITCODE -ne 0) { throw 'Command-sequence compilation failed.' }
& $Nasm.Source -f bin boot/boot.asm -o build/boot.bin
if ($LASTEXITCODE -ne 0) { throw 'Boot-sector assembly failed.' }
& $Nasm.Source -I./ -f bin kernel/kernel.asm -o build/kernel.bin
if ($LASTEXITCODE -ne 0) { throw 'Kernel assembly failed.' }

$BootBytes = (Get-Item build/boot.bin).Length
$KernelBytes = (Get-Item build/kernel.bin).Length
if ($BootBytes -ne 512) { throw "Boot sector must be 512 bytes; got $BootBytes." }
if ($KernelBytes -gt 16384) { throw "Kernel exceeds 16 KiB; got $KernelBytes bytes." }

$Image = [byte[]]::new(2880 * 512)
$Boot = [System.IO.File]::ReadAllBytes((Join-Path $ProjectRoot 'build/boot.bin'))
$Kernel = [System.IO.File]::ReadAllBytes((Join-Path $ProjectRoot 'build/kernel.bin'))
[Array]::Copy($Boot, 0, $Image, 0, $Boot.Length)
[Array]::Copy($Kernel, 0, $Image, 512, $Kernel.Length)
[System.IO.File]::WriteAllBytes((Join-Path $ProjectRoot 'build/voyager-x86.img'), $Image)

$OutputDirectory = Join-Path $ProjectRoot 'output'
New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
$OutputImage = Join-Path $OutputDirectory 'voyager-x86.img'
Copy-Item -LiteralPath (Join-Path $ProjectRoot 'build/voyager-x86.img') -Destination $OutputImage -Force
$Gcc = Get-Command gcc -ErrorAction SilentlyContinue
if ($Gcc) {
    $Launcher = Join-Path $OutputDirectory 'Voyager-X86.exe'
    & $Gcc.Source -O2 -s -mwindows -Wall -Wextra (Join-Path $ProjectRoot 'launcher/main.c') -o $Launcher
    if ($LASTEXITCODE -ne 0) { throw 'Windows launcher compilation failed.' }
    Write-Host "Launcher built: output/Voyager-X86.exe"
} else {
    Write-Warning 'MinGW GCC was not found; the boot image was built, but output/Voyager-X86.exe was not compiled.'
}

Write-Host "Image built: build/voyager-x86.img (1,474,560 bytes)"
Write-Host "Boot sector: $BootBytes bytes; kernel: $KernelBytes bytes"
