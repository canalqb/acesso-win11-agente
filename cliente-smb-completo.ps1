$ErrorActionPreference = 'Stop'
# Base: post @CanalQb "Compartilhamento Windows 11: Corrija Credenciais e SMB 2026"
# Aplica politicas e reinicia apenas os servicos SMB (sem reboot).

Write-Host '[1] Limpando conexoes e credenciais em cache'
net use * /delete /y 2>$null | Out-Null
Get-SmbConnection -ErrorAction SilentlyContinue | Remove-SmbConnection -Force -ErrorAction SilentlyContinue
cmdkey /delete:192.168.0.4 2>$null | Out-Null
cmdkey /delete:QB 2>$null | Out-Null

Write-Host '[1.1] Perfil de rede Privado (metodo 1 do post)'
try { Set-NetConnectionProfile -NetworkCategory Private -ErrorAction Stop }
catch { Write-Host "  aviso: $($_.Exception.Message)" }

Write-Host '[2] Aplicando politicas de cliente SMB'
Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force
Set-SmbClientConfiguration -RequireSecuritySignature $false -Force
reg add HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null
reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null
reg add HKLM\SOFTWARE\WOW6432Node\Policies\Microsoft\Windows\LanmanWorkstation /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null

Write-Host '[3] Reiniciando servicos SMB do cliente (sem reboot)'
sc.exe stop LanmanWorkstation | Out-Null
for ($i = 0; $i -lt 15; $i++) {
    if ((Get-Service LanmanWorkstation).Status -eq 'Stopped') { break }
    Start-Sleep -Seconds 1
}
if ((Get-Service LanmanWorkstation).Status -ne 'Stopped') {
    Write-Host '  sc.exe stop nao concluiu; usando Stop-Service -Force nos dependentes'
    Get-Service -Name LanmanWorkstation -DependentServices | Where-Object Status -ne 'Stopped' |
        ForEach-Object { Stop-Service -Name $_.Name -Force -ErrorAction SilentlyContinue }
    Stop-Service -Name LanmanWorkstation -Force -ErrorAction SilentlyContinue
}
Start-Service -Name LanmanWorkstation
Start-Service -Name Browser -ErrorAction SilentlyContinue

$c = Get-SmbClientConfiguration
Write-Host "EnableInsecureGuestLogons=$($c.EnableInsecureGuestLogons) | RequireSecuritySignature=$($c.RequireSecuritySignature) | LanmanWorkstation=$((Get-Service LanmanWorkstation).Status)"
'CLIENTE_SMB_OK' | Set-Content 'C:\Users\Qb\Desktop\acesso\cliente-smb-ok.txt' -Encoding ASCII
Write-Host 'Pronto: teste \\192.168.0.4\ps2'
