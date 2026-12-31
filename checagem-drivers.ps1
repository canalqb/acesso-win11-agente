$sep = '=' * 72
function Secao([string]$t) { Write-Host "`n$sep`n$t`n$sep" }

Secao 'CONTROLADOR DE VIDEO ATIVO'
Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, DriverDate, AdapterRAM, CurrentHorizontalResolution, CurrentVerticalResolution, Status | Format-List

Secao 'IDS DE HARDWARE (para busca de drivers)'
$alvo = @(Get-PnpDevice | Where-Object { $_.FriendlyName -match 'Intel\(R\) HD Graphics|Realtek|SM Bus|Serial IO|Trusted Execution' -and $_.Status -eq 'OK' })
$linhas = foreach ($d in $alvo) {
    $ids = @((Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data)
    [pscustomobject]@{ Nome = $d.FriendlyName; Classe = $d.Class; IDs = ($ids -join ' | ') }
}
$linhas | Format-List

Secao 'CONTADORES DE MEMORIA / PAGEFILE'
$amostra = Get-Counter '\Memory\Committed Bytes','\Memory\Commit Limit','\Memory\Available MBytes','\Page File(_Total)\% Usage' -SampleInterval 1 -MaxSamples 1 -ErrorAction SilentlyContinue
if ($amostra) {
    $amostra.CounterSamples | ForEach-Object {
        [pscustomobject]@{ Contador = $_.Path; Valor = [math]::Round($_.CookedValue, 2) }
    } | Format-Table -AutoSize
} else { Write-Host 'Contadores indisponiveis nesta sessao' }

Secao 'ARQUIVOS DE HIBERNACAO E PAGEFILE'
Get-Item C:\pagefile.sys, C:\hiberfil.sys, C:\swapfile.sys -Force -ErrorAction SilentlyContinue |
    Select-Object Name, @{n='MB';e={[math]::Round($_.Length/1MB,1)}} | Format-Table -AutoSize
powercfg /a
