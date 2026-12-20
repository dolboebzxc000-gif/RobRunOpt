# RobRunOpt — оптимизация ROB RUN (Kefir, appid 4262460)

Набор PowerShell-скриптов для слабого ПК: правит только файл настроек игры (JSON), параметры Unity
в реестре и конфиг Steam. Файлы игры и память процесса не трогаются.

Подробный разбор «что и зачем», таблица параметров и заметки по железу — в
[`ОТЧЁТ-ОПТИМИЗАЦИЯ.md`](ОТЧЁТ-ОПТИМИЗАЦИЯ.md).

## Скрипты

| Скрипт | Что делает | Параметры |
|---|---|---|
| `apply-settings.ps1` | бэкапит и правит `settings_steam_4262460_<id>.dat` (render_scale 1.4→0.85; vsync/HDR/HBAO/DOF/motion blur/постэффекты/SSR/auto exposure/ui blur/lod cross fade → off; AA → TAA; culling → high; трава → medium; LOD 1.0; anisotropic 2) и ставит в `HKCU:\Software\Kefir\ROB RUN` разрешение 1280×960 + Use Native=1 | `-SettingsPath <файл.dat>` — если файл не в `%USERPROFILE%\AppData\LocalLow\Kefir\ROB RUN\settings` |
| `revert-settings.ps1` | возвращает `settings_original.dat` и разрешение по высоте 960 + Use Native=1 | `-SettingsPath <файл.dat>` |
| `steam-overlay-launchopts.ps1` | в `localconfig.vdf` аккаунта выключает Steam overlay для приложения 4262460 и прописывает launch options `-screen-width 1280 -screen-height 960 -screen-fullscreen 1 -window-mode exclusive`; остальной файл байт-в-байт не меняется | `-VdfPath <файл.vdf>` — если аккаунтов/кандидатов несколько |
| `revert-steam-config.ps1` | возвращает `localconfig.vdf` из последнего `localconfig_backup_*.vdf` | `-VdfPath <файл.vdf>` |
| `boost-watch.ps1` | ждёт процесс `ROB RUN`, пробует поднять приоритет до High; при отказе пишет `BLOCKED` в `boost-watch.log` | — |
| `fps-watch.ps1` | ждёт `ROB RUN`, пишет CSV через `PresentMon.exe` (ETW), после выхода игры считает сводку в `fps-summary.txt` | — |
| `summarize-fps.ps1` | считает avg / медиану / 1% low / min / max по CSV PresentMon | `-Csv <файл.csv>` |

## Запуск

Из папки со скриптами (PowerShell 5.1+):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-settings.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\steam-overlay-launchopts.ps1
```

Если файл настроек или `localconfig.vdf` лежит нестандартно (или нашлось несколько аккаунтов):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-settings.ps1 -SettingsPath "D:\...\settings_steam_4262460_123.dat"
powershell -NoProfile -ExecutionPolicy Bypass -File .\steam-overlay-launchopts.ps1 -VdfPath "D:\Steam\userdata\123\config\localconfig.vdf"
```

Откат — `revert-settings.ps1` и `revert-steam-config.ps1`.

Замер FPS: положить `PresentMon.exe` (v2.6) рядом со скриптами и запустить `fps-watch.ps1`. Без него
`fps-watch.ps1` честно скажет, что `PresentMon.exe` не найден, и выйдет.

## Бэкапы

- `settings_original.dat` — первая копия файла настроек (создаётся один раз), `settings_backup_YYYYMMDD_HHMMSS.dat` — датированные копии перед каждым применением.
- `localconfig_backup_YYYYMMDD_HHMMSS.vdf` — копия `localconfig.vdf` перед правкой Steam.
- Логи: `boost-watch.log`, `fps-watch.log`; сырые CSV: `fps_YYYYMMDD_HHMMSS.csv`; сводка: `fps-summary.txt`.
- Всё перечисленное в `.gitignore` и в репозиторий не входит.

## Про EAC-safe

Скрипты не открывают процесс игры, не читают и не пишут его память, не патчат файлы игры: только JSON
настроек, ветка реестра Unity (`HKCU:\Software\Kefir\ROB RUN`) и `localconfig.vdf` Steam. `boost-watch.ps1`
может получить отказ при попытке поднять приоритет (античит режет хендл) — это отражается в логе как
`BLOCKED`. Проверка FPS через PresentMon идёт через ETW и процесс игры не открывает.

## Проверено

- Профиль настроек и правки реестра применялись на живом ROB RUN (см. `ОТЧЁТ-ОПТИМИЗАЦИЯ.md`).
- Память игры под EAC не читается (ObRegisterCallbacks), поэтому оптимизация только через настройки/конфиги,
  без патчей и инжектов.
- Скрипты переписаны на автопоиск путей (`$env:USERPROFILE`, `$PSScriptRoot`, реестр Steam) и проверены
  только статически/на синтаксис; на чистой машине с другой установкой Steam прогоняй с `-VdfPath`.
