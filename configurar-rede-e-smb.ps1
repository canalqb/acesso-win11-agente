$ErrorActionPreference = 'Stop'
$usuarioConsole = (Get-CimInstance Win32_ComputerSystem).UserName.Split('\')[-1]
$desktop = "C:\Users\$usuarioConsole\Desktop"
$pasta = Join-Path $desktop 'ps2'
Write-Host "Usuario do console: $usuarioConsole | Pasta: $pasta"

# 1. Visibilidade na rede e ping (perfil Privado)
Set-NetConnectionProfile -NetworkCategory Private
$icmp = @(Get-NetFirewallRule -Direction Inbound | Where-Object { $_.DisplayName -match 'Echo Request|ICMPv4' -and $_.Profile -match 'Private' })
foreach ($r in $icmp) { Enable-NetFirewallRule -Name $r.Name }
if (-not @($icmp | Where-Object Enabled).Count) {
    New-NetFirewallRule -Name 'Permitir-Ping-Privado' -DisplayName 'Echo Request ICMPv4 (rede privada)' `
        -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -Profile Private | Out-Null
}

# 2. Contas locais sem senha (espelha a estacao QB: conta 'ps2'; 'Qb' para acesso sem prompt daqui)
foreach ($u in @('ps2','Qb')) {
    if (-not (Get-LocalUser -Name $u -ErrorAction SilentlyContinue)) { net user $u "" /add | Out-Null }
}
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LimitBlankPasswordUse -Value 0 -Type DWord

# 3. Pasta na Area de Trabalho + permissao NTFS (Todos = S-1-1-0)
New-Item -ItemType Directory -Force -Path $pasta | Out-Null
icacls.exe $pasta /grant '*S-1-1-0:(OI)(CI)F' | Out-Null

# 4. Compartilhamento SMB 'ps2' com controle total
if (Get-SmbShare -Name 'ps2' -ErrorAction SilentlyContinue) { Remove-SmbShare -Name 'ps2' -Force }
New-SmbShare -Name 'ps2' -Path $pasta -FullAccess @('ps2','Qb') | Out-Null
try { Grant-SmbShareAccess -Name 'ps2' -AccountName '*S-1-1-0' -AccessRight Full -Force -ErrorAction Stop | Out-Null }
catch { Grant-SmbShareAccess -Name 'ps2' -AccountName 'Todos' -AccessRight Full -Force | Out-Null }

# 5. Firewall SMB restrito a rede local
if (-not (Get-NetFirewallRule -Name 'SMB-ps2-LAN' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'SMB-ps2-LAN' -DisplayName 'Compartilhamento SMB ps2 (LAN)' `
        -Direction Inbound -Protocol TCP -LocalPort 445 -RemoteAddress '192.168.0.0/24' `
        -Action Allow -Profile Any | Out-Null
}
Set-Service LanmanServer -StartupType Automatic
Start-Service LanmanServer

Write-Host "`n=== EVIDENCIAS ==="
Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory, IPv4Connectivity | Format-Table -AutoSize
Write-Host '--- Regras ICMP / SMB ---'
Get-NetFirewallRule -Direction Inbound -Enabled True | Where-Object { $_.DisplayName -match 'Echo Request|ICMPv4|ps2' } |
    Select-Object DisplayName, Profile | Format-Table -AutoSize
Write-Host '--- Compartilhamento ---'
Get-SmbShare -Name 'ps2' | Select-Object Name, Path | Format-List
Get-SmbShareAccess -Name 'ps2' | Format-Table -AutoSize
icacls.exe $pasta
Write-Host '--- Usuarios e LSA ---'
Get-LocalUser -Name ps2, Qb | Select-Object Name, Enabled, PasswordRequired | Format-Table -AutoSize
(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa').LimitBlankPasswordUse
