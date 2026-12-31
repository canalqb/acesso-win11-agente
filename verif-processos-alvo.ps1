Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'configurar-rede-e-smb|Set-NetConnectionProfile' } |
    Select-Object ProcessId, Name, CommandLine | Format-List
Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory | Format-Table -AutoSize
