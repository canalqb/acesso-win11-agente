Write-Host '=== DEBLOAT / SISTEMA APOS ==='
Write-Host "Appx instalados: $(@(Get-AppxPackage).Count)"
Write-Host "Programas desinstalaveis: $(@(Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* -EA SilentlyContinue | Where-Object DisplayName).Count)"
Write-Host "Dispositivos com erro: $(@(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0).Count)"
$c = Get-SmbServerConfiguration
$p = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
Write-Host "SMB: RequireSecuritySignature=$($c.RequireSecuritySignature) RestrictNullSessAccess=$($p.restrictnullsessaccess) NullSessionShares=$($p.NullSessionShares -join ',')"
Write-Host "TRIM: $((fsutil behavior query DisableDeleteNotify) -join ' | ')"
Get-ScheduledTask -TaskName 'ScheduledDefrag' -EA SilentlyContinue | Select-Object TaskName, State | Format-Table -AutoSize
Get-CimInstance Win32_PageFileSetting | ForEach-Object { Write-Host "Pagefile: $($_.Name) $($_.InitialSize)/$($_.MaximumSize) MB" }
Get-Service sshd, wuauserv, UsoSvc, WaaSMedicSvc, SysMain | ForEach-Object { Write-Host "Servico $($_.Name): $($_.Status)/$($_.StartType)" }
Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -EA SilentlyContinue | Select-Object NoAutoUpdate, AUOptions | Format-List
Write-Host '=== LOG DO WIN11DEBLOAT ==='
Get-ChildItem "$env:LOCALAPPDATA\Win11Debloat\Logs" -EA SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 2 Name, Length, LastWriteTime | Format-Table -AutoSize
