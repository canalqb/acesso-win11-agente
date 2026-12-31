$sep = '=' * 72
function Secao([string]$t) { Write-Host "`n$sep`n$t`n$sep" }
Secao 'COMPARTILHAMENTOS SMB (QB)'
Get-SmbShare -ErrorAction SilentlyContinue | Select-Object Name, Path, Description, ShareType | Format-Table -AutoSize
Secao 'PERMISSOES DE COMPARTILHAMENTO'
foreach ($s in (Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\$$' })) {
    Write-Host "--- $($s.Name) ($($s.Path)) ---"
    Get-SmbShareAccess -Name $s.Name | Select-Object Name, AccessControlType, AccountType, AccessRight | Format-Table -AutoSize
    icacls $s.Path
}
Secao 'CONFIGURACAO DO SERVIDOR SMB'
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol, EnableSMB2Protocol, EncryptData, RejectUnencryptedAccess, AutoShareServer | Format-List
Secao 'REGISTRO LANMANSERVER'
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' |
    Select-Object RestrictNullSessAccess, NullSessionShares, NullSessionPipes, EnableSecuritySignature, RequireSecuritySignature | Format-List
Secao 'CONTA GUEST'
Get-LocalUser -Name Guest -ErrorAction SilentlyContinue | Select-Object Name, Enabled | Format-Table -AutoSize
