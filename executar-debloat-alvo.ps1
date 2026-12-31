$ErrorActionPreference = 'Continue'
$cache = 'C:\Users\PS2_PC\AppData\Local\agente\Win11DebloatCache'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$engine = Join-Path $cache 'Win11Debloat.ps1'
if (-not (Test-Path $engine)) {
    $zip = Join-Path $cache 'Win11Debloat.zip'
    try {
        Invoke-WebRequest -Uri 'https://github.com/Raphire/Win11Debloat/releases/latest/download/Win11Debloat.zip' `
            -OutFile $zip -UseBasicParsing -MaximumRedirection 5 -ErrorAction Stop
        Expand-Archive -Path $zip -DestinationPath $cache -Force
        Remove-Item $zip -Force -ErrorAction SilentlyContinue
    } catch { "DOWNLOAD_ERRO: $($_.Exception.Message)" | Out-File 'C:\Temp\debloat-resultado.txt' }
}
$encontrado = Get-ChildItem -Path $cache -Recurse -Filter 'Win11Debloat.ps1' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($encontrado) { $engine = $encontrado.FullName }
if (Test-Path $engine) {
    & $engine -Silent -CreateRestorePoint -RunDefaults -DisableTelemetry -DisableSuggestions `
        -DisableBing -DisableCopilot -DisableRecall -DisableWidgets -DisableStartRecommended `
        -DisableTransparency -DisableAnimations -DisableDeliveryOptimization -DisableEdgeStartup `
        -DisableBackgroundApps -DisableLockscreenTips -DisableStartWebView2 -ShowKnownFileExt `
        -AppRemovalTarget CurrentUser
    "EXIT=$LASTEXITCODE" | Out-File 'C:\Temp\debloat-resultado.txt'
} else { 'MOTOR_INDISPONIVEL' | Out-File 'C:\Temp\debloat-resultado.txt' }

fsutil behavior set DisableDeleteNotify 0 | Out-Null
Enable-ScheduledTask -TaskName 'ScheduledDefrag' -TaskPath '\Microsoft\Windows\Defrag\' -ErrorAction SilentlyContinue
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\SysMain' -Name Start -Value 4 -Type DWord -Force
try { Disable-MMAgent -PageCombining -ErrorAction SilentlyContinue } catch {}
