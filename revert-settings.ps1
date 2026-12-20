# Откат настроек ROB RUN к оригиналу (до оптимизации)
param([string]$SettingsPath = '')
$ErrorActionPreference = 'Stop'
$optDir = $PSScriptRoot
$orig = Join-Path $optDir 'settings_original.dat'
if (-not (Test-Path -LiteralPath $orig)) {
    throw "Нет бэкапа settings_original.dat в $optDir — сначала запусти apply-settings.ps1."
}
if (-not $SettingsPath) {
    $gameSettings = Join-Path $env:USERPROFILE 'AppData\LocalLow\Kefir\ROB RUN\settings'
    $found = @(Get-ChildItem -Path $gameSettings -Filter 'settings_steam_4262460_*.dat' -ErrorAction SilentlyContinue |
               Sort-Object LastWriteTime -Descending)
    if ($found.Count -eq 0) {
        throw "Настройки ROB RUN не найдены в $gameSettings — укажи путь через -SettingsPath <файл.dat>."
    }
    $SettingsPath = $found[0].FullName
}
if (-not (Test-Path -LiteralPath $SettingsPath)) { throw "Файл настроек не найден: $SettingsPath" }
Copy-Item $orig $SettingsPath -Force
$reg = 'HKCU:\Software\Kefir\ROB RUN'
Set-ItemProperty $reg -Name 'Screenmanager Resolution Height_h2627697771'     -Value 960 -Type DWord
Set-ItemProperty $reg -Name 'Screenmanager Resolution Use Native_h1405027254' -Value 1   -Type DWord
Write-Host 'Откат выполнен: оригинальные настройки и разрешение восстановлены.'
