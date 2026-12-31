# Executar NO PC NOVO (192.168.0.90), em PowerShell como Administrador.
# Usa apenas o OpenSSH Server nativo do Windows 11; nenhum software de terceiros.
# A senha de winadmin e pedida na tela e nunca e gravada em arquivo.
$ErrorActionPreference = 'Stop'

$ControleIp  = '192.168.0.2'
$Usuario     = 'winadmin'
$ChavePublica = 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsuoxkNlYiWbGusPnn4mkocH7FVNjBbT1Hfd88qfXtP win11-setup@QB'

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Abra o PowerShell como Administrador e rode novamente.'
}

# 1. Ativar OpenSSH Server nativo
Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null

# 2. Conta local dedicada de administracao
if (-not (Get-LocalUser -Name $Usuario -ErrorAction SilentlyContinue)) {
    $senha = Read-Host "Crie uma senha forte para '$Usuario'" -AsSecureString
    New-LocalUser -Name $Usuario -Password $senha -PasswordNeverExpires -Description 'Acesso SSH de configuracao' | Out-Null
}
Add-LocalGroupMember -Group 'Administrators' -Member $Usuario -ErrorAction SilentlyContinue
$sidUsuario = '*' + (Get-LocalUser -Name $Usuario).SID.Value

# 3. Instalar a chave publica da estacao QB
#    Usuarios administradores no Win32-OpenSSH leem administrators_authorized_keys;
#    gravamos tambem no .ssh do usuario para cobrir qualquer configuracao.
$dirUsuario = "C:\Users\$Usuario\.ssh"
New-Item -ItemType Directory -Force -Path $dirUsuario | Out-Null
$arquivoUsuario = Join-Path $dirUsuario 'authorized_keys'
[IO.File]::WriteAllText($arquivoUsuario, $ChavePublica + "`r`n")
icacls.exe $arquivoUsuario /inheritance:r | Out-Null
icacls.exe $arquivoUsuario /grant "${sidUsuario}:F" | Out-Null
icacls.exe $arquivoUsuario /grant '*S-1-5-18:F' | Out-Null

$arquivoAdmins = 'C:\ProgramData\ssh\administrators_authorized_keys'
[IO.File]::WriteAllText($arquivoAdmins, $ChavePublica + "`r`n")
icacls.exe $arquivoAdmins /inheritance:r | Out-Null
icacls.exe $arquivoAdmins /grant '*S-1-5-32-544:F' | Out-Null
icacls.exe $arquivoAdmins /grant '*S-1-5-18:F' | Out-Null

# 4. Shell padrao do SSH = PowerShell
New-Item -Path 'HKLM:\SOFTWARE\OpenSSH' -Force | Out-Null
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell `
    -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' `
    -PropertyType String -Force | Out-Null

# 5. Servico e firewall: porta 22 apenas para a estacao QB
Set-Service -Name sshd -StartupType Automatic
Start-Service -Name sshd
if (-not (Get-NetFirewallRule -Name 'sshd-setup-qb' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'sshd-setup-qb' -DisplayName 'OpenSSH Server (somente estacao QB)' `
        -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress $ControleIp `
        -Action Allow -Profile Any | Out-Null
}
# Desativa a regra padrao ampla (porta 22 aberta para toda a rede), se existir
$regraPadrao = Get-NetFirewallRule -Name 'sshd' -ErrorAction SilentlyContinue
if ($regraPadrao) {
    $enderecos = (Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $regraPadrao).RemoteAddress
    if ($enderecos -contains '*') { Set-NetFirewallRule -Name 'sshd' -Enabled False }
}

# 6. Verificacao local
Write-Host ''
Get-Service sshd | Format-Table Name, Status, StartType -AutoSize
Get-NetFirewallRule -Name 'sshd-setup-qb' | Format-Table Name, Enabled, Direction, LocalPort, RemoteAddress -AutoSize
Write-Host 'PRONTO. Na estacao QB, execute: ssh win11-novo'
Write-Host 'A senha ainda esta ativa; so sera desativada depois que eu confirmar o login por chave.'
