$ErrorActionPreference = 'Stop'
# Exigir senha ao retornar do suspensao/protetor de tela (Windows 11)
$power = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\0e796bdb-100d-47d6-a2d5-f7d2daa51f51'
New-Item -Path $power -Force | Out-Null
New-ItemProperty -Path $power -Name ACSettingIndex -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $power -Name DCSettingIndex -Value 1 -PropertyType DWord -Force | Out-Null
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaverIsSecure -Value '1' -Type String
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaveActive -Value '1' -Type String
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaveTimeOut -Value '900' -Type String

Write-Host '--- EVIDENCIA ---'
Get-ItemProperty $power | Select-Object ACSettingIndex, DCSettingIndex | Format-List
Get-ItemProperty 'HKCU:\Control Panel\Desktop' | Select-Object ScreenSaveActive, ScreenSaveTimeOut, ScreenSaverIsSecure | Format-List
Write-Host '--- DEBLOAT ---'
Get-ScheduledTaskInfo -TaskName 'Agente_Debloat' -ErrorAction SilentlyContinue | Select-Object LastTaskResult
Get-Content 'C:\Temp\debloat-resultado.txt' -ErrorAction SilentlyContinue
