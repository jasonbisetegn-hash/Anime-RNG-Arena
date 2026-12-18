# Verifies the toolchain and runs format check, lint, tests and a Rojo build.
# Run from the project root:  powershell -ExecutionPolicy Bypass -File scripts\check.ps1
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$fail = 0
function Step($name, [scriptblock]$cmd) {
    Write-Host "== $name" -ForegroundColor Cyan
    & $cmd
    if ($LASTEXITCODE -ne 0) { Write-Host "   FAILED ($name)" -ForegroundColor Red; $script:fail++ }
}
foreach ($t in "git", "rokit", "rojo", "stylua", "selene", "lune") {
    $c = Get-Command $t -ErrorAction SilentlyContinue
    if ($c) { Write-Host ("{0,-8} {1}" -f $t, (& $t --version 2>&1 | Select-Object -First 1)) }
    else { Write-Host ("{0,-8} MISSING" -f $t) -ForegroundColor Yellow; $fail++ }
}
Step "rojo sourcemap" { rojo sourcemap default.project.json -o sourcemap.json }
Step "rojo build"     { New-Item -ItemType Directory -Force build | Out-Null; rojo build default.project.json -o build/AnimeRNGArena.rbxl }
Step "stylua --check" { stylua --check src tests }
# Selene: src runs in Roblox (root selene.toml, std "roblox"); tests run in Lune and are linted from
# tests/ with tests/selene.toml (std "lune" = Roblox base + string require). The combined output is saved as UTF-8.
Step "selene" {
    New-Item -ItemType Directory -Force build | Out-Null
    $report = @(& selene src 2>&1)
    $srcCode = $LASTEXITCODE
    Push-Location tests
    $report += @(& selene . 2>&1)
    $testCode = $LASTEXITCODE
    Pop-Location
    $lines = $report | ForEach-Object { "$_" }
    $lines | Write-Host
    $lines | Out-File -Encoding utf8 build/selene-report.txt
    $global:LASTEXITCODE = [int](($srcCode -ne 0) -or ($testCode -ne 0))
}
Step "lune tests"     { lune run tests/run.luau }
# Boots the built place (Main and every service) and checks the map exists before anyone spawns.
Step "boot smoke"     { lune run tests/Boot.luau build/AnimeRNGArena.rbxl }
if ($fail -eq 0) { Write-Host "ALL CHECKS PASSED" -ForegroundColor Green; exit 0 }
Write-Host "$fail check(s) failed" -ForegroundColor Red; exit 1
