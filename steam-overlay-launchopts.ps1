# ROB RUN (appid 4262460) — Steam per-app overlay OFF + Unity launch options.
# Edits ONLY the per-account userdata\<id>\config\localconfig.vdf, inside apps/4262460 block:
#   "LaunchOptions"    "-screen-width 1280 -screen-height 960 -screen-fullscreen 1 -window-mode exclusive"
#   "OverlayAppEnable" "0"
# Method: graceful Steam shutdown -> backup -> byte-preserving insert -> relaunch Steam.
# Login tokens / cloud / other apps are untouched (insert is pure ASCII, rest of file byte-identical).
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
    if ($cands.Count -eq 0) { throw 'localconfig.vdf not found in Steam userdata - pass -VdfPath <file.vdf>.' }
    if ($cands.Count -gt 1) {
        throw ("Found {0} localconfig.vdf files: {1} - pass -VdfPath to pick one." -f $cands.Count, ($cands -join '; '))
    }
    $VdfPath = $cands[0]
}
if (-not (Test-Path -LiteralPath $VdfPath)) { throw "File not found: $VdfPath" }
$vdf = (Resolve-Path -LiteralPath $VdfPath).Path

$steamExe = ''
$root = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $vdf)))
if ($root) { $steamExe = Join-Path $root 'steam.exe' }
if (-not (Test-Path -LiteralPath $steamExe)) {
    $steamExe = ($steamRoots | ForEach-Object { Join-Path $_ 'steam.exe' } |
                 Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1)
}
if (-not $steamExe) { throw 'steam.exe not found - check the Steam installation.' }
$stamp    = Get-Date -Format 'yyyyMMdd_HHmmss'
$bak      = Join-Path $optDir "localconfig_backup_$stamp.vdf"

function Step($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }

# --- 1. Graceful Steam shutdown (steam.exe and steamwebhelper only) ---
Step 'Shutting down Steam gracefully (steam.exe -shutdown)...'
Start-Process -FilePath $steamExe -ArgumentList '-shutdown'
$deadline = (Get-Date).AddSeconds(20)
while ((Get-Date) -lt $deadline -and (Get-Process -Name steam -ErrorAction SilentlyContinue)) {
    Start-Sleep -Milliseconds 500
}
if (Get-Process -Name steam -ErrorAction SilentlyContinue) {
    Step 'Graceful shutdown timed out - forcing steam/steamwebhelper exit.'
    Stop-Process -Name steam -Force -ErrorAction SilentlyContinue
    Start-Sleep 2
}
Get-Process -Name steamwebhelper -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$deadline = (Get-Date).AddSeconds(10)
while ((Get-Date) -lt $deadline -and (Get-Process -Name steam, steamwebhelper -ErrorAction SilentlyContinue)) {
    Start-Sleep -Milliseconds 500
}
if (Get-Process -Name steam, steamwebhelper -ErrorAction SilentlyContinue) {
    throw 'Steam processes still alive - ABORTING, no edit made.'
}
Step 'Steam fully stopped.'

# --- 2. Backup ---
Copy-Item $vdf $bak
Step "Backup: $bak"

# --- 3. Byte-preserving edit (Latin1 round-trip keeps every original byte intact) ---
$enc   = [System.Text.Encoding]::GetEncoding(28591)
$bytes = [IO.File]::ReadAllBytes($vdf)
$orig  = $enc.GetString($bytes)

if ($orig.Contains('"LaunchOptions"') -or $orig.Contains('"OverlayAppEnable"')) {
    throw 'Keys already present somewhere in file - ABORTING to avoid duplicates.'
}

# Unique anchor: the apps/4262460 block is the only place where "4262460_eula_0" follows the appid key.
$rx = [regex]::new('("4262460"\r?\n\t+\{\r?\n)(\t+)("4262460_eula_0")')
$matches = $rx.Matches($orig)
if ($matches.Count -ne 1) { throw "Expected exactly 1 anchor match, got $($matches.Count) - ABORTING." }
$m      = $matches[0]
$indent = $m.Groups[2].Value
$nl     = if ($orig.Contains("`r`n")) { "`r`n" } else { "`n" }

$launch = '-screen-width 1280 -screen-height 960 -screen-fullscreen 1 -window-mode exclusive'
$insert = $indent + '"LaunchOptions"' + "`t`t" + '"' + $launch + '"' + $nl +
          $indent + '"OverlayAppEnable"' + "`t`t" + '"0"' + $nl

$new = $orig.Substring(0, $m.Groups[3].Index) + $insert + $orig.Substring($m.Groups[3].Index)

# Integrity: removing the inserted block must reproduce the original byte-for-byte.
$check = $new.Remove($m.Groups[3].Index, $insert.Length)
if (-not $check.Equals($orig, [System.StringComparison]::Ordinal)) {
    throw 'Integrity check failed - ABORTING, file not written.'
}
[IO.File]::WriteAllBytes($vdf, $enc.GetBytes($new))
Step "Edit written: +$($insert.Length) bytes (LaunchOptions + OverlayAppEnable=0)."

# --- 4. Relaunch Steam after the edit ---
Start-Process -FilePath $steamExe -WorkingDirectory (Split-Path $steamExe)
Step 'Steam relaunched. Done.'
