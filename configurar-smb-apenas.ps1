$ErrorActionPreference = 'Stop'
$usuarioConsole = (Get-CimInstance Win32_ComputerSystem).UserName.Split('\')[-1]
$pasta = "C:\Users\$usuarioConsole\Desktop\ps2"
Write-Host "[1] Usuario do console: $usuarioConsole | Pasta: $pasta"
New-Item -ItemType Directory -Force -Path $pasta | Out-Null

Write-Host '[2] Criando contas locais sem senha (se ausentes)'
foreach ($u in @('ps2','Qb')) {
    if (-not (Get-LocalUser -Name $u -ErrorAction SilentlyContinue)) {
        cmd.exe /c "net user $u "" /add" | Out-Null
        Write-Host "  criada: $u"
    } else { Write-Host "  existente: $u" }
}

Write-Host '[3] LimitBlankPasswordUse = 0 (logon de rede sem senha, sem Guest)'
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LimitBlankPasswordUse -Value 0 -Type DWord

Write-Host '[4] Permissao NTFS: Todos (S-1-1-0) controle total'
icacls.exe $pasta /grant '*S-1-1-0:(OI)(CI)F' | Out-Null

Write-Host '[5] Compartilhamento SMB ps2'
if (Get-SmbShare -Name 'ps2' -ErrorAction SilentlyContinue) { Remove-SmbShare -Name 'ps2' -Force }
New-SmbShare -Name 'ps2' -Path $pasta -FullAccess @('ps2','Qb') | Out-Null
try { Grant-SmbShareAccess -Name 'ps2' -AccountName '*S-1-1-0' -AccessRight Full -Force -ErrorAction Stop | Out-Null }
catch { Grant-SmbShareAccess -Name 'ps2' -AccountName 'Todos' -AccessRight Full -Force | Out-Null }

Write-Host '[6] Firewall TCP 445 (LAN)'
if (-not (Get-NetFirewallRule -Name 'SMB-ps2-LAN' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'SMB-ps2-LAN' -DisplayName 'Compartilhamento SMB ps2 (LAN)' `
        -Direction Inbound -Protocol TCP -LocalPort 445 -RemoteAddress '192.168.0.0/24' `
        -Action Allow -Profile Any | Out-Null
}
Set-Service LanmanServer -StartupType Automatic
Start-Service LanmanServer

Write-Host '[7] Evidencias'
Get-SmbShare -Name 'ps2' | Select-Object Name, Path | Format-List
Get-SmbShareAccess -Name 'ps2' | Format-Table -AutoSize
icacls.exe $pasta
Get-LocalUser -Name ps2, Qb | Select-Object Name, Enabled, PasswordRequired | Format-Table -AutoSize
Write-Host "LimitBlankPasswordUse=$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa').LimitBlankPasswordUse)"
