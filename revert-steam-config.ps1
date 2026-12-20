# Откат: восстанавливает localconfig.vdf из последнего бэкапа RobRunOpt.
# Steam закрывается, файл возвращается байт-в-байт, Steam запускается снова.
param([string]$VdfPath = '')
$ErrorActionPreference = 'Stop'
$optDir = $PSScriptRoot

$steamRoots = @()
$regSteam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
if ($regSteam) { $steamRoots += $regSteam }
foreach ($base in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) {
    if ($base) { $steamRoots += (Join-Path $base 'Steam') }
}
$steamRoots = @($steamRoots | Select-Object -Unique)

if (-not $VdfPath) {
    $cands = @()
    foreach ($r in $steamRoots) {
        $ud = Join-Path $r 'userdata'
        if (Test-Path -LiteralPath $ud) {
            $cands += @(Get-ChildItem -Path $ud -Directory -ErrorAction SilentlyContinue |
                ForEach-Object { Join-Path $_.FullName 'config\localconfig.vdf' } |
                Where-Object { Test-Path -LiteralPath $_ })
        }
    }
    $cands = @($cands | Select-Object -Unique)
    if ($cands.Count -eq 0) { throw 'localconfig.vdf не найден в userdata Steam — укажи путь через -VdfPath <файл.vdf>.' }
    if ($cands.Count -gt 1) {
        throw ("Найдено несколько localconfig.vdf ({0}): {1} — выбери один и передай -VdfPath." -f $cands.Count, ($cands -join '; '))
    }
    $VdfPath = $cands[0]
}
if (-not (Test-Path -LiteralPath $VdfPath)) { throw "Файл не найден: $VdfPath" }
$vdf = (Resolve-Path -LiteralPath $VdfPath).Path

$steamExe = ''
$root = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $vdf)))
if ($root) { $steamExe = Join-Path $root 'steam.exe' }
if (-not (Test-Path -LiteralPath $steamExe)) {
    $steamExe = ($steamRoots | ForEach-Object { Join-Path $_ 'steam.exe' } |
                 Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1)
}
if (-not $steamExe) { throw 'steam.exe не найден — укажи Steam вручную или проверь установку.' }

$bak = Get-ChildItem $optDir -Filter 'localconfig_backup_*.vdf' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $bak) { throw 'Бэкап localconfig_backup_*.vdf не найден в папке скрипта.' }
Write-Host "Восстанавливаю из: $($bak.FullName)"

Start-Process -FilePath $steamExe -ArgumentList '-shutdown'
$deadline = (Get-Date).AddSeconds(20)
while ((Get-Date) -lt $deadline -and (Get-Process -Name steam -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 500 }
if (Get-Process -Name steam -ErrorAction SilentlyContinue) { Stop-Process -Name steam -Force; Start-Sleep 2 }
Get-Process -Name steamwebhelper -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$deadline = (Get-Date).AddSeconds(10)
while ((Get-Date) -lt $deadline -and (Get-Process -Name steam, steamwebhelper -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 500 }
if (Get-Process -Name steam, steamwebhelper -ErrorAction SilentlyContinue) { throw 'Steam не закрылся — откат прерван.' }

Copy-Item $bak.FullName $vdf -Force
Write-Host 'Файл восстановлен.'
Start-Process -FilePath $steamExe -WorkingDirectory (Split-Path $steamExe)
Write-Host 'Steam перезапущен. Откат завершён.'
