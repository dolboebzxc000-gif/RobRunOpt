# ROB RUN — оптимизация графики для Intel UHD / i3-1215U
# Правит только файл настроек игры (JSON) + разрешение в реестре Unity.
# Файлы игры и память процесса НЕ трогаются — EAC-safe.
param([string]$SettingsPath = '')
$ErrorActionPreference = 'Stop'

$optDir = $PSScriptRoot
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
$settingsPath = (Resolve-Path -LiteralPath $SettingsPath).Path
New-Item -ItemType Directory -Force -Path $optDir | Out-Null

# Бэкап (оригинал сохраняем один раз, плюс датированная копия)
if (-not (Test-Path "$optDir\settings_original.dat")) {
    Copy-Item $settingsPath "$optDir\settings_original.dat"
}
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
Copy-Item $settingsPath "$optDir\settings_backup_$stamp.dat"

$j = [IO.File]::ReadAllText($settingsPath)

# Точечные замены: только графика, остальное (звук/сенса/чат) байт-в-байт
$pairs = @(
    @('"render_scale_setting":1.39999998', '"render_scale_setting":0.85'),
    @('"vsync_setting":true',              '"vsync_setting":false'),
    @('"depth_of_field":true',             '"depth_of_field":false'),
    @('"hdr_setting":true',                '"hdr_setting":false'),
    @('"hbao_setting":true',               '"hbao_setting":false'),
    @('"motion_blur_setting":true',        '"motion_blur_setting":false'),
    @('"lod_bias_setting":0.600000024',    '"lod_bias_setting":1.0'),
    @('"lod_bias_setting":0.5',            '"lod_bias_setting":1.0'),
    @('"anti_aliasing_mode_id_setting":"disabled"', '"anti_aliasing_mode_id_setting":"taa"'),
    @('"renderers_culling_preset_id_setting":"low"', '"renderers_culling_preset_id_setting":"high"'),
    @('"grass_vibile_distance_factor_setting":"low"', '"grass_vibile_distance_factor_setting":"medium"'),
    @('"anisotropic_filtering":0',         '"anisotropic_filtering":2')
)
foreach ($p in $pairs) {
    if ($j.Contains($p[0])) { $j = $j.Replace($p[0], $p[1]) }
    else { Write-Host "НЕ НАЙДЕНО (пропущено): $($p[0])" }
}

# Ключи, которых не было в файле (стояли дефолты = включено)
if ($j.Contains('"post_processing_setting"')) {
    Write-Host 'Профиль уже применён — новые ключи не дублирую.'
} else {
    $insert = ',"post_processing_setting":false' +
              ',"additional_lights_setting":false' +
              ',"additional_cast_lights_setting":false' +
              ',"screen_space_reflections_setting":false' +
              ',"auto_exposure_setting":false' +
              ',"ui_blur_setting":false' +
              ',"lod_cross_fade_setting":false' +
              ',"anisotropic_filtering":2'
    $j = $j.Substring(0, $j.Length - 1) + $insert + '}'
}

# UTF-8 без BOM, как оригинал
[IO.File]::WriteAllText($settingsPath, $j, (New-Object System.Text.UTF8Encoding $false))
Write-Host "Настройки записаны: $settingsPath"

# Реестр Unity: стартовое окно 1280x960 (растяг 4:3), Use Native = 1 как в оригинале
$reg = 'HKCU:\Software\Kefir\ROB RUN'
Set-ItemProperty $reg -Name 'Screenmanager Resolution Width_h182942802'      -Value 1280 -Type DWord
Set-ItemProperty $reg -Name 'Screenmanager Resolution Height_h2627697771'     -Value 960  -Type DWord
Set-ItemProperty $reg -Name 'Screenmanager Resolution Use Native_h1405027254' -Value 1    -Type DWord
Write-Host 'Реестр: разрешение 1280x960 (растяг), Use Native = 1'
Write-Host 'ГОТОВО. Запускай игру — настройки применятся на этапе LoadSettings.'
