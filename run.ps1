param(
    [string]$SequencePath = 'sequences/BOOT_DIAGNOSTICS.seq'
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

& (Join-Path $ProjectRoot 'build.ps1') -SequencePath $SequencePath
$Qemu = Get-Command qemu-system-i386 -ErrorAction SilentlyContinue
if (-not $Qemu) { $Qemu = Get-Command qemu-system-x86_64 -ErrorAction SilentlyContinue }
$QemuExecutable = if ($Qemu) { $Qemu.Source } else { $null }
if (-not $QemuExecutable) {
    $QemuPath = Join-Path $env:ProgramFiles 'qemu\qemu-system-i386.exe'
    if (Test-Path -LiteralPath $QemuPath) { $QemuExecutable = $QemuPath }
}
if (-not $QemuExecutable) {
    $QemuPath = Join-Path $env:ProgramFiles 'qemu\qemu-system-x86_64.exe'
    if (Test-Path -LiteralPath $QemuPath) { $QemuExecutable = $QemuPath }
}
if (-not $QemuExecutable) {
    throw 'The image was built, but QEMU was not found. Install QEMU to boot build/voyager-x86.img.'
}
$Launcher = Join-Path $ProjectRoot 'output/Voyager-X86.exe'
if (Test-Path -LiteralPath $Launcher) {
    Start-Process -FilePath $Launcher -WorkingDirectory (Join-Path $ProjectRoot 'output')
    exit 0
}
& $QemuExecutable -drive "format=raw,file=$(Join-Path $ProjectRoot 'build/voyager-x86.img'),if=floppy"
