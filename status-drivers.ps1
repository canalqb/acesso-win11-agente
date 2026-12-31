Get-Process -Id 8828 -ErrorAction SilentlyContinue | Select-Object Id, CPU, Responding, StartTime | Format-List
Get-Process TiWorker, TrustedInstaller, wuauclt -ErrorAction SilentlyContinue | Select-Object Name, Id, CPU | Format-Table -AutoSize
Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName -match 'Intel\(R\) HD Graphics|RTL8723B' } |
    Select-Object DeviceName, DriverVersion, DriverDate | Format-Table -AutoSize
Get-ScheduledTaskInfo -TaskName 'Acesso_InstalarDrivers' | Select-Object LastTaskResult, LastRunTime | Format-List
