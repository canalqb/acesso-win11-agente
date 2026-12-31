$ErrorActionPreference = 'Stop'

Write-Host '=== 1. MEMORIA VIRTUAL (6144 MB fixos) ==='
$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.AutomaticManagedPagefile) {
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
}
$pf = Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'C:\pagefile.sys' }
if ($pf) {
    Set-CimInstance -InputObject $pf -Property @{ InitialSize = 6144; MaximumSize = 6144 }
} else {
    New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys'; InitialSize = 6144; MaximumSize = 6144 } | Out-Null
}
Get-CimInstance Win32_ComputerSystem | Select-Object AutomaticManagedPagefile | Format-List
Get-CimInstance Win32_PageFileSetting | Select-Object Name, InitialSize, MaximumSize | Format-Table -AutoSize

Write-Host '=== 2. SERVICOS DESNECESSARIOS ==='
foreach ($s in @('DiagTrack','DoSvc','SysMain')) {
    Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
    Set-Service -Name $s -StartupType Disabled
}
Get-Service DiagTrack, DoSvc, SysMain | Select-Object Name, Status, StartType | Format-Table -AutoSize

Write-Host '=== 3. INICIO AUTOMATICO DO ONEDRIVE ==='
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'OneDriveSetup' -ErrorAction SilentlyContinue
$tarefas = @(Get-ScheduledTask -TaskName 'OneDrive Startup Task*' -ErrorAction SilentlyContinue)
foreach ($t in $tarefas) { Disable-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath | Out-Null }
Write-Host "  Tarefas de startup do OneDrive desativadas: $($tarefas.Count)"

Write-Host '=== 4. CAPACIDADES OPCIONAIS SEM USO ==='
foreach ($cap in @('Language.Handwriting~~~pt-BR~0.0.1.0','Language.OCR~~~pt-BR~0.0.1.0','Media.WindowsMediaPlayer~~~~0.0.12.0')) {
    Remove-WindowsCapability -Online -Name $cap -ErrorAction SilentlyContinue | Out-Null
    Write-Host "  $cap -> $((Get-WindowsCapability -Online -Name $cap -ErrorAction SilentlyContinue).State)"
}

Write-Host '=== 5. HIBERNACAO / INICIALIZACAO RAPIDA ==='
powercfg /h off
powercfg /a | Select-String 'Hibernar|Inicializa' | ForEach-Object { $_.Line.Trim() }

Write-Host '=== 6. EFEITOS VISUAIS (4 GB / GPU legada) ==='
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarAnimations -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name MinAnimate -Value '0' -Type String
Write-Host '  Transparencia e animacoes desativadas (ClearType preservado)'

Write-Host '=== 7. LIMPEZA DE ARQUIVOS DO SETUP ==='
Unregister-ScheduledTask -TaskName 'Acesso_InstalarDrivers' -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item 'C:\Temp\acesso-drivers' -Recurse -Force -ErrorAction SilentlyContinue
Write-Host '  Tarefa temporaria e pasta C:\Temp\acesso-drivers removidas'
