Write-Host '--- SERVICOS PARANDO / COM PROBLEMA ---'
Get-Service | Where-Object { $_.Status -in @('StopPending','StartPending','PausePending') } |
    Select-Object Name, Status, StartType | Format-Table -AutoSize
Write-Host '--- PROCESSOS RELEVANTES ---'
Get-Process | Where-Object { $_.ProcessName -match 'shutdown|TiWorker|TrustedInstaller|winlogon|explorer|OneDrive|WUDF|usoclient|MuSonics' } |
    Select-Object ProcessName, Id, CPU, Responding, SessionId | Format-Table -AutoSize
Write-Host '--- EVENTOS RECENTES DE SHUTDOWN ---'
Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=(Get-Date).AddMinutes(-20)} |
    Where-Object { $_.Id -in @(1074,109,6006,6008,6009,7001,7002,7034,7035,7036) -or $_.Message -match 'deslig|reinici|shut|reboot' } |
    Select-Object -First 15 TimeCreated, Id, ProviderName, Message | Format-List
