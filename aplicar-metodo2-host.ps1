$ErrorActionPreference = 'Stop'
# Metodo 2 literal do post @CanalQb + sessao nula, SEM ForceGuest=1 (preserva winadmin SSH)
$guest = Get-LocalUser | Where-Object { $_.SID.Value -like '*-501' } | Select-Object -First 1
if (-not $guest) { throw 'Conta Guest (RID 501) nao encontrada.' }
Enable-LocalUser -SID $guest.SID.Value
Write-Host "Guest habilitada: $($guest.Name) / Enabled=$((Get-LocalUser -SID $guest.SID.Value).Enabled)"

Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name EveryoneIncludesAnonymous -Value 1 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RestrictAnonymous -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LimitBlankPasswordUse -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name RestrictNullSessAccess -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name NullSessionShares -Value @('ps2') -Type MultiString -Force
Set-SmbServerConfiguration -RequireSecuritySignature $false -Force
Set-NetConnectionProfile -NetworkCategory Private
Restart-Service LanmanServer -Force

Write-Host '--- EVIDENCIA HOST ---'
$c = Get-SmbServerConfiguration
$p = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
$l = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
Write-Host "RequireSecuritySignature=$($c.RequireSecuritySignature) | RestrictNullSessAccess=$($p.restrictnullsessaccess) | NullSessionShares=$($p.NullSessionShares -join ',')"
Write-Host "EveryoneIncludesAnonymous=$($l.EveryoneIncludesAnonymous) | RestrictAnonymous=$($l.RestrictAnonymous) | LimitBlankPasswordUse=$($l.LimitBlankPasswordUse)"
Write-Host "Rede: $((Get-NetConnectionProfile).NetworkCategory) | LanmanServer: $((Get-Service LanmanServer).Status)"
