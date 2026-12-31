$ErrorActionPreference = 'Stop'
# Acesso anonimo (sessao nula) ao compartilhamento ps2, sem Guest e sem senha
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name RestrictNullSessAccess -Value 0 -Type DWord
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name NullSessionShares -Value @('ps2') -Type MultiString
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name EveryoneIncludesAnonymous -Value 1 -Type DWord
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RestrictAnonymous -Value 0 -Type DWord
Restart-Service LanmanServer
Write-Host '--- REGISTRO SERVIDOR ---'
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' | Select-Object RestrictNullSessAccess, NullSessionShares | Format-List
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' | Select-Object EveryoneIncludesAnonymous, RestrictAnonymous, LimitBlankPasswordUse | Format-List
Write-Host '--- COMPARTILHAMENTO ---'
Get-SmbShare -Name ps2 | Select-Object Name, Path
Get-SmbShareAccess -Name ps2 | Format-Table -AutoSize
