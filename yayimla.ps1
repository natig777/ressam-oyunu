# Yeni versiya buraxir: .\yayimla.ps1 1.0.1 "Ne deyisdi"
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version, [string]$Notes = "Versiya $Version")
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$godot = if ($env:GODOT) { $env:GODOT } else { (Get-Command Godot*_console.exe | Select-Object -First 1).Source }
function Assert-Ok($what) { if ($LASTEXITCODE -ne 0) { throw "$what alinmadi" } }

if (git tag --list "v$Version") { throw "v$Version artiq var" }
[IO.File]::WriteAllText("$PWD\version.txt", $Version)
New-Item -ItemType Directory -Force build | Out-Null
Remove-Item build\RessamOyunu.exe, build\ressam-oyunu.pck -ErrorAction SilentlyContinue
& $godot --headless --path . --export-release Windows build/RessamOyunu.exe | Out-Null
& $godot --headless --path . --export-pack Windows build/ressam-oyunu.pck | Out-Null
if (-not (Test-Path build\RessamOyunu.exe) -or -not (Test-Path build\ressam-oyunu.pck)) { throw 'Export alinmadi' }

git add -A; Assert-Ok 'git add'
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -m "v$Version - $Notes"; Assert-Ok 'git commit' }
git tag "v$Version"; Assert-Ok 'git tag'
git push origin HEAD "v$Version"; Assert-Ok 'git push'
gh release create "v$Version" build/RessamOyunu.exe build/ressam-oyunu.pck --title "v$Version" --notes $Notes; Assert-Ok 'gh release'
