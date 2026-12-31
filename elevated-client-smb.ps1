$ErrorActionPreference = 'Stop'
$params = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
Set-ItemProperty -Path $params -Name AllowInsecureGuestAuth -Value 1 -Type DWord -Force
# Limpa apenas sessoes SMB para o PC novo, preservando outros mapeamentos
Get-SmbConnection -ServerName '192.168.0.4' -ErrorAction SilentlyContinue | Remove-SmbConnection -Force -ErrorAction SilentlyContinue
"AllowInsecureGuestAuth=$((Get-ItemProperty $params).AllowInsecureGuestAuth)" |
    Set-Content 'C:\Users\Qb\Desktop\acesso\uac-smb-ok.txt' -Encoding ASCII
