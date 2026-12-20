param([string]$Csv)
# Сводка по CSV PresentMon: средний FPS, медиана, 1% low, мин/макс
$dir = Split-Path $Csv -Parent
$log = Join-Path $dir 'fps-watch.log'
function Log($m) { Add-Content -Path $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) }

if (-not (Test-Path $Csv)) { Log "нет кадров в $Csv"; return }
$rows = Import-Csv $Csv
$ms = @($rows | ForEach-Object { [double]$_.'msBetweenPresents' } | Where-Object { $_ -gt 0 -and $_ -lt 2000 })
if ($ms.Count -lt 10) { Log "слишком мало кадров: $($ms.Count) в $Csv"; return }

$fps = @($ms | ForEach-Object { 1000.0 / $_ })
$sorted = $fps | Sort-Object
$avg = ($fps | Measure-Object -Average).Average
$med = $sorted[[int]($sorted.Count / 2)]
$low1 = $sorted[[int]($sorted.Count * 0.01)]
$min = $sorted[0]
$max = $sorted[-1]
$dur = ($ms | Measure-Object -Sum).Sum / 1000

$line = "{0}: кадров={1} длит={2:F0}с avg={3:F1} med={4:F1} 1%low={5:F1} min={6:F1} max={7:F1}" -f `
    (Split-Path $Csv -Leaf), $ms.Count, $dur, $avg, $med, $low1, $min, $max
Log $line
Add-Content -Path (Join-Path $dir 'fps-summary.txt') -Value $line