# Segundo inventario SOMENTE LEITURA (apps internos, drivers, hardware IDs, servicos).
$sep = '=' * 72
function Secao([string]$t) { Write-Host "`n$sep`n$t`n$sep" }

Secao 'IDENTIFICACAO DO FABRICANTE / BIOS'
Get-CimInstance Win32_ComputerSystemProduct | Select-Object Vendor, Name, Version, IdentifyingNumber, UUID | Format-List
Get-CimInstance Win32_BIOS | Select-Object Manufacturer, SMBIOSBIOSVersion, ReleaseDate | Format-List
Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer, Product, Version | Format-List

Secao 'TODOS OS APPS DA LOJA (inclusive Microsoft)'
Get-AppxPackage | Select-Object Name, Publisher, Version | Sort-Object Name | Format-Table -AutoSize

Secao 'DRIVERS DOS DISPOSITIVOS PRINCIPAIS'
Get-CimInstance Win32_PnPSignedDriver |
    Where-Object { $_.DeviceName -match 'Intel\(R\) HD Graphics|Realtek|Bluetooth|SM Bus|Serial IO|Trusted Execution|Basic Display|Audio' } |
    Select-Object DeviceName, DriverVersion, DriverDate, Manufacturer, InfName |
    Sort-Object DeviceName | Format-Table -AutoSize

Secao 'IDS DE HARDWARE (para busca de drivers)'
$alvo = Get-PnpDevice | Where-Object { $_.FriendlyName -match 'Intel\(R\) HD Graphics|Realtek|SM Bus|Serial IO|Trusted Execution' -and $_.Status -eq 'OK' }
foreach ($d in $alvo) {
    $ids = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -EA SilentlyContinue).Data
    [pscustomobject]@{ Nome = $d.FriendlyName; Classe = $d.Class; IDs = ($ids -join ' | ') }
} | Format-List

Secao 'PACOTES DE DRIVER DE TERCEIROS NO REPOSITORIO (pnputil)'
pnputil /enum-drivers | Select-String -Pattern 'Nome publicado|Nome do.inf|Fornecedor|Versão|Published Name|Driver Version|Provider' | Select-Object -First 60 | ForEach-Object { $_.Line }

Secao 'SERVICOS EM EXECUCAO (nao criticos / terceiros)'
Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -and $_.StartMode -eq 'Auto' } |
    Select-Object Name, DisplayName, PathName | Sort-Object DisplayName | Format-Table -AutoSize

Secao 'TAREFAS AGENDADAS COM INICIO AUTOMATICO'
Get-ScheduledTask | Where-Object { $_.State -eq 'Ready' -and $_.Triggers.CimClass.CimClassName -match 'Logon|Boot' } |
    Select-Object TaskName, TaskPath | Sort-Object TaskPath, TaskName | Format-Table -AutoSize

Secao 'CONTADORES DE MEMORIA / PAGEFILE (amostra)'
Get-Counter '\Memory\Committed Bytes','\Memory\Commit Limit','\Memory\Available MBytes','\Page File(_Total)\% Usage','\Page File(_Total)\Current Usage' -SampleInterval 1 -MaxSamples 2 -EA SilentlyContinue |
    ForEach-Object { $_.CounterSamples } | Select-Object Path, CookedValue | Format-Table -AutoSize

Secao 'ULTIMAS ATUALIZACOES INSTALADAS'
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 HotFixID, Description, InstalledOn | Format-Table -AutoSize
