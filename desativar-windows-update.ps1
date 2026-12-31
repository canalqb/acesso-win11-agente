$ErrorActionPreference = 'Continue'

Write-Host '=== 1. POLITICAS DE UPDATE (REGISTRO) ==='
$au = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
$wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
New-Item -Path $au -Force | Out-Null
New-Item -Path $wu -Force | Out-Null
New-ItemProperty -Path $au -Name NoAutoUpdate -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $au -Name AUOptions -Value 2 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $au -Name AUPowerManagement -Value 0 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $wu -Name SetDisableUXWUAccess -Value 1 -PropertyType DWord -Force | Out-Null
Get-ItemProperty $au | Select-Object NoAutoUpdate, AUOptions, AUPowerManagement | Format-List
Get-ItemProperty $wu | Select-Object SetDisableUXWUAccess | Format-List

Write-Host '=== 2. SERVICOS ==='
foreach ($s in @('wuauserv','UsoSvc','WaaSMedicSvc')) {
    try { Stop-Service -Name $s -Force -ErrorAction Stop } catch { Write-Host "  stop $s : $($_.Exception.Message)" }
    try { Set-Service -Name $s -StartupType Disabled -ErrorAction Stop } catch { Write-Host "  disable $s : $($_.Exception.Message)" }
    # fallback via registro (Start=4 = Disabled) se o servico for protegido
    if ((Get-Service -Name $s -ErrorAction SilentlyContinue).StartType -ne 'Disabled') {
        Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -Name Start -Value 4 -Type DWord -Force
        Write-Host "  $s : Start=4 gravado no registro"
    }
}
Get-Service wuauserv, UsoSvc, WaaSMedicSvc | Select-Object Name, Status, StartType | Format-Table -AutoSize

Write-Host '=== 3. TAREFAS AGENDADAS DO WINDOWS UPDATE ==='
$tarefas = @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\WindowsUpdate\*' -ErrorAction SilentlyContinue)
foreach ($t in $tarefas) {
    if ($t.State -ne 'Disabled') {
        try { Disable-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction Stop | Out-Null } catch { Write-Host "  falha $($t.TaskName): $($_.Exception.Message)" }
    }
}
Write-Host "Tarefas em \WindowsUpdate: $($tarefas.Count) | desativadas: $(@($tarefas | Where-Object State -eq 'Disabled').Count)"
Get-ScheduledTask -TaskPath '\Microsoft\Windows\WindowsUpdate\*' -ErrorAction SilentlyContinue |
    Select-Object TaskName, State | Format-Table -AutoSize

Write-Host '=== 4. VERIFICACAO DE SERVICOS PROTEGIDOS ==='
foreach ($s in @('wuauserv','UsoSvc','WaaSMedicSvc')) {
    $reg = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -Name Start -ErrorAction SilentlyContinue).Start
    Write-Host "$s : RegisterStart=$reg"
}
