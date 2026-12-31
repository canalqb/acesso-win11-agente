Write-Host '--- ESTADO ATUAL ---'
Get-Service DiagTrack, DoSvc, SysMain | Select-Object Name, Status, StartType | Format-Table -AutoSize
Write-Host '--- TENTATIVA VIA SC.EXE PARA DOSVC ---'
sc.exe config DoSvc start= disabled
sc.exe stop DoSvc
Write-Host '--- ESTADO DEPOIS ---'
Get-Service DiagTrack, DoSvc, SysMain | Select-Object Name, Status, StartType | Format-Table -AutoSize
Write-Host '--- HIBERNACAO ---'
powercfg /a
