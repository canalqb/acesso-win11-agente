$d = Get-ItemProperty 'HKCU:\Control Panel\Desktop'
$p = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\0e796bdb-100d-47d6-a2d5-f7d2daa51f51'
Write-Host "ACSettingIndex=$($p.ACSettingIndex) DCSettingIndex=$($p.DCSettingIndex) ScreenSaverIsSecure=$($d.ScreenSaverIsSecure) ScreenSaveActive=$($d.ScreenSaveActive) ScreenSaveTimeOut=$($d.ScreenSaveTimeOut)"
