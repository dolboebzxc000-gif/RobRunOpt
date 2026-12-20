# Страж FPS для ROB RUN.
# Ждёт процесс игры -> пишет PresentMon CSV (ETW, процесс игры не трогает, EAC-safe)
# -> игра закрылась -> сводка в fps-summary.txt -> ждёт следующий запуск.
$dir = $PSScriptRoot
$log = Join-Path $dir 'fps-watch.log'
$pidFile = Join-Path $dir 'fps-watch.pid'

function Log($m) { Add-Content -Path $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) }

# защита от второго стража
if (Test-Path $pidFile) {
    $old = Get-Content $pidFile -ErrorAction SilentlyContinue
    if ($old -and (Get-Process -Id $old -ErrorAction SilentlyContinue)) { exit }
}
Set-Content -Path $pidFile -Value $PID

if (-not (Test-Path -LiteralPath (Join-Path $dir 'PresentMon.exe'))) {
    Log 'PresentMon.exe не найден рядом со скриптом — положи его в папку и перезапусти.'
    Remove-Item $pidFile -ErrorAction SilentlyContinue
    exit 1
}

Log "страж запущен (pid=$PID)"
try {
    while ($true) {
        $proc = Get-Process -Name 'ROB RUN' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($proc) {
            $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
            $csv = Join-Path $dir "fps_$stamp.csv"
            Log "игра найдена pid=$($proc.Id), запись -> $csv"
            $pm = Start-Process -FilePath (Join-Path $dir 'PresentMon.exe') `
                -ArgumentList @('--process_name', 'ROB RUN.exe', '--terminate_on_proc_exit',
                                '--output_file', $csv, '--no_console_stats', '--stop_existing_session') `
                -PassThru -WindowStyle Hidden
            $pm.WaitForExit()
            Log "запись завершена, считаю сводку"
            try { & (Join-Path $dir 'summarize-fps.ps1') -Csv $csv } catch { Log "ошибка сводки: $_" }
            Start-Sleep 5
        }
        Start-Sleep 10
    }
}
finally {
    Remove-Item $pidFile -ErrorAction SilentlyContinue
    Log "страж остановлен"
}