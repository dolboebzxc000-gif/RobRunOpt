# Бустер приоритета процесса ROB RUN (EAC-safe попытка).
# Ждёт процесс игры -> пробует поднять приоритет до High.
# EAC может резать права хендла (ObRegisterCallbacks) — тогда честно пишем BLOCKED.
$dir = $PSScriptRoot
$log = Join-Path $dir 'boost-watch.log'
function Log($m) { Add-Content -Path $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) }
Log "boost-watch запущен (pid=$PID)"
$done = $false
while ($true) {
    $p = Get-Process -Name 'ROB RUN' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) {
        if (-not $done) {
            try { $p.PriorityClass = 'High'; Log "приоритет High установлен (pid=$($p.Id))" }
            catch { Log "приоритет BLOCKED (EAC режет хендл): $($_.Exception.Message)" }
            $done = $true
        }
    } else { $done = $false }
    Start-Sleep 5
}