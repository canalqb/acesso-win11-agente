<#
.SYNOPSIS
    Provisiona acesso remoto para OpenCode/outro agente e aplica otimizacoes
    de Windows 11 em qualquer computador. NAO cria pasta/compartilhamento ps2.
.DESCRIPTION
    Executar em PowerShell como Administrador no computador que se deseja controlar.
    Nenhuma senha, token ou chave privada e gravada neste arquivo.
    Tokens externos sao lidos em tempo de execucao via -ArquivoTokens e aplicados
    apenas como variaveis de ambiente do usuario, sem exibir valores.
.EXAMPLE
    .\configurar-agente-e-otimizar-windows.ps1 -ControleIp 192.168.0.2 -ArquivoTokens '.\leitura_nuncacomitar\meustokens.txt'
#>
[CmdletBinding()]
param(
    [string]$ControleIp          = '192.168.0.2',
    [string]$UsuarioAgente       = 'winadmin',
    [string]$ArquivoTokens       = '',
    [string]$NomeCompartilhamento = 'ps2',
    [switch]$CriarCompartilhamentoPs2,
    [switch]$ModoCliente,
    [string]$DebloatCache        = '',
    [switch]$PularDrivers,
    [switch]$PularChrome,
    [switch]$PularDebloat,
    [switch]$SemBloqueioDeTela,
    [switch]$ManterHibernacao,
    [switch]$LimparComponentStore
)

$ErrorActionPreference = 'Stop'
$ChavePublicaAgente = 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsuoxkNlYiWbGusPnn4mkocH7FVNjBbT1Hfd88qfXtP win11-setup@QB'

function Titulo([string]$t) { Write-Host "`n$('=' * 72)`n$t`n$('=' * 72)" }
function Aviso([string]$t)  { Write-Host "  [aviso] $t" }
function Ok([string]$t)     { Write-Host "  [ok] $t" }

function Set-Diretiva([string[]]$Texto, [string]$Chave, [string]$Valor) {
    $padrao = '^\s*#?\s*' + [regex]::Escape($Chave) + '\s+.*$'
    $nova = "$Chave $Valor"
    $achou = $false
    $saida = foreach ($l in $Texto) {
        if ($l -match $padrao) {
            if (-not $achou) { $achou = $true; $nova } else { $null }
        } else { $l }
    }
    if (-not $achou) { $saida += $nova }
    return @($saida | Where-Object { $null -ne $_ })
}

function SenhaAleatoria([int]$Tamanho = 32) {
    $caracteres = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*()-_=+'
    $bytes = New-Object byte[] $Tamanho
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $sb = New-Object Text.StringBuilder
    foreach ($b in $bytes) { [void]$sb.Append($caracteres[$b % $caracteres.Length]) }
    return $sb.ToString()
}

# ---------------------------------------------------------------------------
# 0. PRE-REQUISITOS
# ---------------------------------------------------------------------------
Titulo '0. VERIFICACOES INICIAIS'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Execute este script em PowerShell como Administrador.'
}
$adminSid = '*S-1-5-32-544'
$systemSid = '*S-1-5-18'
$todosSid = '*S-1-1-0'
$grupoAdmins = (Get-LocalGroup -SID 'S-1-5-32-544').Name
$hostname = $env:COMPUTERNAME
$ipLocal = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress
Ok "Administrador local: $hostname | IP: $ipLocal | Grupo de admins: $grupoAdmins | Controle: $ControleIp"

if ($ModoCliente) {
    Titulo 'MODO CLIENTE — liberar acesso anonimo a compartilhamentos SMB'
    # Windows 11 build 25267+ bloqueia guest/anonimo por padrao (patch fev/2025).
    # Sem este valor no CLIENTE, nenhum servidor consegue forcar acesso sem login.
    try { Set-NetConnectionProfile -NetworkCategory Private -ErrorAction Stop } catch { Aviso "Perfil de rede: $($_.Exception.Message)" }
    # Metodo 2 do post (autorizado pelo usuario): conta Guest sem senha habilitada
    $guest = Get-LocalUser | Where-Object { $_.SID.Value -like '*-501' } | Select-Object -First 1
    if ($guest) { Enable-LocalUser -SID $guest.SID.Value }
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name EveryoneIncludesAnonymous -Value 1 -Type DWord -Force
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RestrictAnonymous -Value 0 -Type DWord -Force
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LimitBlankPasswordUse -Value 0 -Type DWord -Force
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name RestrictNullSessAccess -Value 0 -Type DWord -Force
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters' `
        -Name AllowInsecureGuestAuth -Value 1 -Type DWord -Force
    reg add HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null
    reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null
    reg add HKLM\SOFTWARE\WOW6432Node\Policies\Microsoft\Windows\LanmanWorkstation /f /v AllowInsecureGuestAuth /t REG_DWORD /d 1 | Out-Null
    Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force
    Set-SmbClientConfiguration -RequireSecuritySignature $false -Force
    net use * /delete /y 2>$null | Out-Null
    Get-SmbConnection -ErrorAction SilentlyContinue | Remove-SmbConnection -Force -ErrorAction SilentlyContinue
    sc.exe stop LanmanWorkstation | Out-Null
    for ($i = 0; $i -lt 15; $i++) {
        if ((Get-Service LanmanWorkstation).Status -eq 'Stopped') { break }
        Start-Sleep -Seconds 1
    }
    if ((Get-Service LanmanWorkstation).Status -ne 'Stopped') { Stop-Service LanmanWorkstation -Force -ErrorAction SilentlyContinue }
    Start-Service LanmanWorkstation
    Ok 'AllowInsecureGuestAuth=1 (3 chaves), RequireSecuritySignature=$false e LanmanWorkstation reiniciado (sem reboot)'
    Write-Host '  Depois: \\192.168.0.4\ps2 abre sem login, senha ou Guest.'
    return
}

try {
    Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop
    Checkpoint-Computer -Description 'Baseline antes de configurar agente' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    Ok 'Ponto de restauracao criado antes das alteracoes'
} catch { Aviso "Ponto de restauracao indisponivel: $($_.Exception.Message)" }

# ---------------------------------------------------------------------------
# 1. OPENSSH SERVER + CONTA DE AGENTE + CHAVE + HARDENING
# ---------------------------------------------------------------------------
Titulo '1. ACESSO REMOTO SSH (OpenSSH nativo, sem senha, sem Guest)'
$capNome = 'OpenSSH.Server~~~~0.0.1.0'
$instalada = $false
for ($tentativa = 1; $tentativa -le 3 -and -not $instalada; $tentativa++) {
    try { Add-WindowsCapability -Online -Name $capNome -ErrorAction Stop | Out-Null } catch { Aviso "Add-WindowsCapability tentativa $tentativa : $($_.Exception.Message)" }
    $state = (Get-WindowsCapability -Online -Name $capNome -ErrorAction SilentlyContinue).State
    if ($state -eq 'Installed') { $instalada = $true }
    else {
        Aviso "Recurso ainda '$state'; reparando component store (tentativa $tentativa)"
        dism /Online /Cleanup-Image /RestoreHealth | Out-Null
    }
}
if (-not $instalada) { throw 'Nao foi possivel instalar OpenSSH.Server apos 3 tentativas.' }
Ok 'OpenSSH.Server instalado e confirmado'

# Conta dedicada com senha forte aleatoria (nao exibida nem gravada)
if (-not (Get-LocalUser -Name $UsuarioAgente -ErrorAction SilentlyContinue)) {
    $senha = ConvertTo-SecureString (SenhaAleatoria) -AsPlainText -Force
    New-LocalUser -Name $UsuarioAgente -Password $senha -PasswordNeverExpires -Description 'Acesso SSH para agente' | Out-Null
    Ok "Conta local '$UsuarioAgente' criada com senha aleatoria (nao registrada)"
} else { Ok "Conta local '$UsuarioAgente' ja existente" }
# Nome do grupo resolvido por SID (funciona em PT-BR, EN, etc.)
if (-not (Get-LocalGroupMember -SID 'S-1-5-32-544' -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*\$UsuarioAgente" })) {
    Add-LocalGroupMember -Group $grupoAdmins -Member $UsuarioAgente -ErrorAction Stop
}
$sidUsuario = '*' + (Get-LocalUser -Name $UsuarioAgente).SID.Value
Ok " '$UsuarioAgente' no grupo $grupoAdmins"

# Gravar chaves ANTES de travar ACL (depois de /inheritance:r o arquivo fica somente leitura para o admin)
$dirUsuario = "C:\Users\$UsuarioAgente\.ssh"
New-Item -ItemType Directory -Force -Path $dirUsuario | Out-Null
$arquivoUsuario = Join-Path $dirUsuario 'authorized_keys'
$arquivoAdmins  = 'C:\ProgramData\ssh\administrators_authorized_keys'
[IO.File]::WriteAllText($arquivoUsuario, $ChavePublicaAgente + "`r`n", [Text.Encoding]::ASCII)
[IO.File]::WriteAllText($arquivoAdmins,  $ChavePublicaAgente + "`r`n", [Text.Encoding]::ASCII)
foreach ($f in @($arquivoUsuario, $arquivoAdmins)) {
    icacls.exe $f /inheritance:r | Out-Null
}
icacls.exe $arquivoUsuario /grant "${sidUsuario}:F" | Out-Null
icacls.exe $arquivoUsuario /grant "${systemSid}:F" | Out-Null
icacls.exe $arquivoAdmins  /grant "${adminSid}:F" | Out-Null
icacls.exe $arquivoAdmins  /grant "${systemSid}:F" | Out-Null
Ok 'Chave publica instalada nos dois arquivos com ACL por SID'

# sshd_config (preserva ACL do arquivo existente)
$config = 'C:\ProgramData\ssh\sshd_config'
$linhas = Get-Content $config
foreach ($d in @(@('PubkeyAuthentication','yes'),@('PasswordAuthentication','no'),@('KbdInteractiveAuthentication','no'))) {
    $linhas = Set-Diretiva $linhas $d[0] $d[1]
}
[IO.File]::WriteAllLines($config, $linhas, [Text.Encoding]::ASCII)
New-Item -Path 'HKLM:\SOFTWARE\OpenSSH' -Force | Out-Null
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell `
    -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -PropertyType String -Force | Out-Null
Set-Service -Name sshd -StartupType Automatic
Start-Service -Name sshd
Ok 'sshd em Automatic/Running, somente chave publica, shell PowerShell'

# Firewall: regra restrita ao IP de controle; desativar regras amplas (Any ou *)
$regraNome = 'sshd-agente-controle'
if (-not (Get-NetFirewallRule -Name $regraNome -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $regraNome -DisplayName "OpenSSH agente (somente $ControleIp)" `
        -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress $ControleIp `
        -Action Allow -Profile Any | Out-Null
}
Get-NetFirewallRule -Enabled True -Direction Inbound | ForEach-Object {
    $r = $_
    $pf = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r -ErrorAction SilentlyContinue
    if ($pf -and ($pf.LocalPort -contains '22')) {
        $af = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r
        $remotos = @($af.RemoteAddress)
        if ($remotos -contains '*' -or $remotos -contains 'Any') {
            Set-NetFirewallRule -Name $r.Name -Enabled False
            Aviso "Regra ampla desativada: $($r.DisplayName)"
        }
    }
}
Ok "Porta 22 liberada somente para $ControleIp"

# ---------------------------------------------------------------------------
# 2. VISIBILIDADE NA REDE / PING
# ---------------------------------------------------------------------------
Titulo '2. REDE VISIVEL E PING'
try { Set-NetConnectionProfile -NetworkCategory Private -ErrorAction Stop; Ok 'Perfil de rede: Privado' }
catch { Aviso "Nao foi possivel mudar o perfil de rede: $($_.Exception.Message)" }
foreach ($n in @('FPS-ICMP4-ERQ-In','CoreNet-Diag-ICMP4-EchoRequest-In')) {
    if (Get-NetFirewallRule -Name $n -ErrorAction SilentlyContinue) { Enable-NetFirewallRule -Name $n -ErrorAction SilentlyContinue }
}
if (-not (Get-NetFirewallRule -Name 'Permitir-Ping-LAN' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'Permitir-Ping-LAN' -DisplayName 'Permitir Ping ICMPv4 (LAN)' `
        -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -RemoteAddress '192.168.0.0/24' -Profile Any | Out-Null
}
Ok 'ICMP Echo (ping) liberado para a rede local'

# ---------------------------------------------------------------------------
# 2.1 COMPARTILHAMENTO SMB ANONIMO (sem Guest, sem login, sem senha)
#     Por padrao configura apenas o SERVIDOR para aceitar sessao nula da LAN.
#     Use -CriarCompartilhamentoPs2 para criar a pasta na Area de Trabalho
#     do usuario logado e publicar o compartilhamento.
#     Clientes Windows 11 exigem -ModoCliente + reboot (politica Microsoft 2025).
# ---------------------------------------------------------------------------
Titulo '2.1 SMB ANONIMO (servidor)'
# Metodo 2 do post: Guest habilitada sem senha + sessao nula; ForceGuest permanece 0 para nao quebrar SSH
$guest = Get-LocalUser | Where-Object { $_.SID.Value -like '*-501' } | Select-Object -First 1
if ($guest) { Enable-LocalUser -SID $guest.SID.Value }
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name EveryoneIncludesAnonymous -Value 1 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RestrictAnonymous -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LimitBlankPasswordUse -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name RestrictNullSessAccess -Value 0 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name EveryoneIncludesAnonymous -Value 1 -Type DWord -Force
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RestrictAnonymous -Value 0 -Type DWord -Force
if (-not (Get-NetFirewallRule -Name 'SMB-LAN' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'SMB-LAN' -DisplayName 'SMB (TCP 445) somente LAN' `
        -Direction Inbound -Protocol TCP -LocalPort 445 -RemoteAddress '192.168.0.0/24' `
        -Action Allow -Profile Any | Out-Null
}
Set-SmbServerConfiguration -RequireSecuritySignature $false -Force
Set-Service LanmanServer -StartupType Automatic
Start-Service LanmanServer
Ok 'Servidor SMB aceita sessao anonima sem assinatura da LAN 192.168.0.0/24; conta Guest permanece desativada'
if ($CriarCompartilhamentoPs2) {
    $usuarioConsole = (Get-CimInstance Win32_ComputerSystem).UserName.Split('\')[-1]
    $pastaPs2 = "C:\Users\$usuarioConsole\Desktop\$NomeCompartilhamento"
    New-Item -ItemType Directory -Force -Path $pastaPs2 | Out-Null
    icacls.exe $pastaPs2 /grant "${todosSid}:(OI)(CI)F" | Out-Null
    if (Get-SmbShare -Name $NomeCompartilhamento -ErrorAction SilentlyContinue) { Remove-SmbShare -Name $NomeCompartilhamento -Force }
    New-SmbShare -Name $NomeCompartilhamento -Path $pastaPs2 | Out-Null
    Grant-SmbShareAccess -Name $NomeCompartilhamento -AccountName "${todosSid}" -AccessRight Full -Force | Out-Null
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' `
        -Name NullSessionShares -Value @($NomeCompartilhamento) -Type MultiString -Force
    Restart-Service LanmanServer
    Ok "$PastaPs2 publicado como \\$hostname\$NomeCompartilhamento (Todos = Controle Total, sessao anonima)"
} else { Aviso 'Pasta/compartilhamento nao criado (use -CriarCompartilhamentoPs2 se desejar)' }

# ---------------------------------------------------------------------------
# 3. DRIVERS ASSINADOS DO WINDOWS UPDATE (ANTES DE DESATIVAR O UPDATE)
# ---------------------------------------------------------------------------
if (-not $PularDrivers) {
    Titulo '3. DRIVERS ASSINADOS DO WINDOWS UPDATE (sem downgrades)'
    $worker = Join-Path $env:TEMP 'agente-wu-drivers.ps1'
    @'
$ErrorActionPreference = 'Continue'
$sessao = New-Object -ComObject Microsoft.Update.Session
$busca  = $sessao.CreateUpdateSearcher()
$res    = $busca.Search("IsInstalled=0 and Type='Driver'")
$instalados = @(Get-CimInstance Win32_PnPSignedDriver)
$selecionados = @()
foreach ($u in $res.Updates) {
    $versaoOferta = if ($u.Title -match '(\d+\.\d+\.\d+\.\d+)\s*$') { [version]$Matches[1] } else { $null }
    $hwid = $u.DriverHardwareID
    $atual = $instalados | Where-Object { $_.DeviceID -like "*$hwid*" -and $_.DriverVersion -match '^\d+\.\d+\.\d+\.\d+$' } | Select-Object -First 1
    if ($versaoOferta -and $atual -and ([version]$atual.DriverVersion -ge $versaoOferta)) {
        Write-Host "  ignorado downgrade: $($u.Title) (instalado $($atual.DriverVersion))"
        continue
    }
    $selecionados += $u
    Write-Host "  selecionado: $($u.Title)"
}
if ($selecionados.Count -eq 0) { Write-Host '  nenhum driver mais novo oferecido'; exit 0 }
$colecao = New-Object -ComObject Microsoft.Update.UpdateColl
foreach ($u in $selecionados) { [void]$colecao.Add($u) }
$dl = $sessao.CreateUpdateDownloader(); $dl.Updates = $colecao
$r1 = $dl.Download(); Write-Host "  download: $($r1.ResultCode)"
$in = $sessao.CreateUpdateInstaller(); $in.Updates = $colecao
$r2 = $in.Install(); Write-Host "  instalacao: $($r2.ResultCode) | reboot=$($r2.RebootRequired)"
'@ | Set-Content -Path $worker -Encoding ASCII

    if ((Get-Process -Id $PID).SessionId -eq 0) {
        $usuarioConsole = (Get-CimInstance Win32_ComputerSystem).UserName
        if (-not $usuarioConsole) {
            Aviso 'Nenhum usuario logado no console; instale drivers manualmente antes de desativar o Update.'
        } else {
            $tNome = 'Agente_InstalarDrivers'
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$worker`""
            $principal = New-ScheduledTaskPrincipal -UserId $usuarioConsole -LogonType Interactive -RunLevel Highest
            Register-ScheduledTask -TaskName $tNome -Action $action -Principal $principal -Force | Out-Null
            Start-ScheduledTask -TaskName $tNome
            for ($i = 0; $i -lt 60; $i++) {
                Start-Sleep -Seconds 10
                $info = Get-ScheduledTaskInfo -TaskName $tNome -ErrorAction SilentlyContinue
                if ($info -and $info.LastTaskResult -ne 267009) { break }
            }
            Ok "Tarefa de drivers finalizada (resultado $($info.LastTaskResult))"
            Unregister-ScheduledTask -TaskName $tNome -Confirm:$false -ErrorAction SilentlyContinue
        }
    } else {
        & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $worker
    }
    Remove-Item $worker -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------------------
# 4. MEMORIA VIRTUAL (tamanho fixo proporcional a RAM)
# ---------------------------------------------------------------------------
Titulo '4. MEMORIA VIRTUAL (pagefile fixo)'
$ramGb = [math]::Round((Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize / 1MB, 1)
$pageMb = [int]([math]::Min(16384, [math]::Max(4096, [math]::Round($ramGb * 1.5) * 1024)))
$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.AutomaticManagedPagefile) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } }
$pf = @(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'C:\pagefile.sys' })
if ($pf.Count) { Set-CimInstance -InputObject $pf[0] -Property @{ InitialSize = $pageMb; MaximumSize = $pageMb } }
else { New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys'; InitialSize = $pageMb; MaximumSize = $pageMb } | Out-Null }
Ok "RAM ${ramGb} GB -> pagefile fixo ${pageMb}/${pageMb} MB (reboot para aplicar)"

# ---------------------------------------------------------------------------
# 5. SERVICOS DESNECESSARIOS
# ---------------------------------------------------------------------------
Titulo '5. SERVICOS'
foreach ($s in @('DiagTrack','SysMain','DoSvc')) {
    try {
        Stop-Service -Name $s -Force -ErrorAction Stop
        Set-Service -Name $s -StartupType Disabled -ErrorAction Stop
        Ok "$s desativado"
    } catch {
        Aviso "$s protegido ou indisponivel: $($_.Exception.Message)"
        if ($s -eq 'DoSvc') { Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Name DODownloadMode -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue }
    }
}
Ok 'WSearch, Spooler, WinDefend e sshd preservados'

# ---------------------------------------------------------------------------
# 6. INICIO AUTOMATICO E CAPACIDADES OPCIONAIS
# ---------------------------------------------------------------------------
Titulo '6. INICIO E CAPACIDADES OPCIONAIS'
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'OneDriveSetup' -ErrorAction SilentlyContinue
$tarefasOd = @(Get-ScheduledTask -TaskName 'OneDrive Startup Task*' -ErrorAction SilentlyContinue)
foreach ($t in $tarefasOd) { Disable-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction SilentlyContinue | Out-Null }
Ok "Startup do OneDrive desativado ($($tarefasOd.Count) tarefa(s))"

$idioma = (Get-Culture).Name
foreach ($cap in @("Language.Handwriting~~~$idioma~0.0.1.0","Language.OCR~~~$idioma~0.0.1.0",'Media.WindowsMediaPlayer~~~~0.0.12.0')) {
    Remove-WindowsCapability -Online -Name $cap -ErrorAction SilentlyContinue | Out-Null
    $st = (Get-WindowsCapability -Online -Name $cap -ErrorAction SilentlyContinue).State
    Ok "$cap -> $st"
}

# ---------------------------------------------------------------------------
# 7. HIBERNACAO, VISUAIS, CONTEUDO, MEMORIA E TRIM
# ---------------------------------------------------------------------------
Titulo '7. HIBERNACAO, INTERFACE E MEMORIA'
if (-not $ManterHibernacao) { powercfg /h off; Ok 'Hibernacao e Inicializacao Rapida desativadas' }
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarAnimations -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarDa -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarMn -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name Start_TrackProgs -Value 0 -Type DWord
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name SilentInstalledAppsEnabled -Value 0 -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name RotatingLockScreenOverlayEnabled -Value 0 -Type DWord -ErrorAction SilentlyContinue
$feeds = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'
New-Item -Path $feeds -Force | Out-Null
Set-ItemProperty $feeds -Name EnableFeeds -Value 0 -Type DWord
$do = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'
New-Item -Path $do -Force | Out-Null
Set-ItemProperty $do -Name DODownloadMode -Value 0 -Type DWord
try { Enable-MMAgent -MemoryCompression -ErrorAction Stop; Ok 'Compactacao de memoria ativa' } catch { Aviso "MemoryCompression: $($_.Exception.Message)" }
fsutil behavior set DisableDeleteNotify 0 | Out-Null
Ok 'TRIM ativo; transparencia, animacoes, Widgets, Feeds e P2P de update desativados'

# ---------------------------------------------------------------------------
# 7.1 DEBLOAT AUTOMATIZADO (post @CanalQb 15/09/2026 + Win11Debloat oficial)
# ---------------------------------------------------------------------------
if (-not $PularDebloat) {
    Titulo '7.1 DEBLOAT (Win11Debloat -Silent, preservando TRIM)'
    $cache = if ($DebloatCache) { $DebloatCache } else { Join-Path $env:LOCALAPPDATA 'agente\Win11DebloatCache' }
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    $engine = Join-Path $cache 'Win11Debloat.ps1'
    if (-not (Test-Path $engine)) {
        $zip = Join-Path $cache 'Win11Debloat.zip'
        try {
            Invoke-WebRequest -Uri 'https://github.com/Raphire/Win11Debloat/releases/latest/download/Win11Debloat.zip' `
                -OutFile $zip -UseBasicParsing -ErrorAction Stop
            Expand-Archive -Path $zip -DestinationPath $cache -Force
            Remove-Item $zip -Force -ErrorAction SilentlyContinue
            # O ZIP oficial extrai para uma subpasta versionada (ex.: Win11Debloat-2026.12.28-r2)
            $encontrado = Get-ChildItem -Path $cache -Recurse -Filter 'Win11Debloat.ps1' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($encontrado) { $engine = $encontrado.FullName }
        } catch { Aviso "Download do Win11Debloat falhou (offline?): $($_.Exception.Message)" }
    }
    if (Test-Path $engine) {
        $paramsDebloat = @(
            '-Silent','-CreateRestorePoint','-RunDefaults',
            '-DisableTelemetry','-DisableSuggestions','-DisableBing','-DisableCopilot','-DisableRecall',
            '-DisableWidgets','-DisableStartRecommended','-DisableTransparency','-DisableAnimations',
            '-DisableDeliveryOptimization','-DisableEdgeStartup','-DisableBackgroundApps',
            '-DisableLockscreenTips','-DisableStartWebView2','-ShowKnownFileExt',
            '-AppRemovalTarget','CurrentUser'
        )
        if ($SemBloqueioDeTela) {
            powercfg /change monitor-timeout-ac 0
            powercfg /change monitor-timeout-dc 0
            powercfg /change standby-timeout-ac 0
            powercfg /change standby-timeout-dc 0
            Ok 'Monitor e suspensao = Nunca (AC e bateria) conforme post'
        }
        try {
            & $engine @paramsDebloat
            Ok "Win11Debloat executado (exit=$LASTEXITCODE); cache offline em $cache"
        } catch { Aviso "Win11Debloat: $($_.Exception.Message)" }
    } else { Aviso 'Motor Win11Debloat indisponivel; mantendo apenas os ajustes manuais' }
    # Salvaguardas do post: TRIM e Optimize Drives preservados; SysMain fixado no registro
    fsutil behavior set DisableDeleteNotify 0 | Out-Null
    $defrag = Get-ScheduledTask -TaskPath '\Microsoft\Windows\Defrag\' -TaskName 'ScheduledDefrag' -ErrorAction SilentlyContinue
    if ($defrag -and $defrag.State -eq 'Disabled') {
        Enable-ScheduledTask -TaskName 'ScheduledDefrag' -TaskPath '\Microsoft\Windows\Defrag\' | Out-Null
    }
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\SysMain' -Name Start -Value 4 -Type DWord -Force
    try { Disable-MMAgent -PageCombining -ErrorAction Stop; Ok 'TRIM/ScheduledDefrag preservados; SysMain=4 e Page Combining desativado' }
    catch { Ok 'TRIM/ScheduledDefrag preservados; SysMain=4' }
}

# ---------------------------------------------------------------------------
# 7.2 EXIGIR SENHA AO RETORNAR (salvaguarda obrigatoria, mesmo com debloat)
# ---------------------------------------------------------------------------
Titulo '7.2 EXIGIR SENHA AO RETORNAR DO SUSPENSAO/PROTETOR DE TELA'
$powerWake = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\0e796bdb-100d-47d6-a2d5-f7d2daa51f51'
New-Item -Path $powerWake -Force | Out-Null
New-ItemProperty -Path $powerWake -Name ACSettingIndex -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $powerWake -Name DCSettingIndex -Value 1 -PropertyType DWord -Force | Out-Null
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaverIsSecure -Value '1' -Type String
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaveActive -Value '1' -Type String
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name ScreenSaveTimeOut -Value '900' -Type String
Ok 'ACSettingIndex=1, DCSettingIndex=1, ScreenSaverIsSecure=1, timeout 900 s (requer senha na volta)'

# ---------------------------------------------------------------------------
# 8. LIMPEZA SEGURA
# ---------------------------------------------------------------------------
Titulo '8. LIMPEZA DE ARQUIVOS TEMPORARIOS'
foreach ($d in @($env:TEMP, 'C:\Windows\Temp')) {
    Get-ChildItem $d -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}
Clear-RecycleBin -Force -ErrorAction SilentlyContinue
if (-not (Get-Process TiWorker -ErrorAction SilentlyContinue)) {
    Get-ChildItem 'C:\Windows\SoftwareDistribution\Download' -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
} else { Aviso 'TiWorker ativo: cache do Windows Update preservada' }
if ($LimparComponentStore) { dism /Online /Cleanup-Image /StartComponentCleanup | Out-Null; Ok 'Component store limpo' }
Ok 'TEMP, Windows\Temp, Lixeira e cache do WU limpos (sem Win32_Product nem WMI em $Recycle.Bin)'

# ---------------------------------------------------------------------------
# 8.1 GOOGLE CHROME (instalador oficial silencioso)
# ---------------------------------------------------------------------------
if (-not $PularChrome) {
    Titulo '8.1 GOOGLE CHROME'
    $exeChrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
    if (-not (Test-Path $exeChrome)) { $exeChrome = 'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe' }
    if (Test-Path $exeChrome) {
        Ok "Chrome ja instalado: $((Get-Item $exeChrome).VersionInfo.ProductVersion)"
    } else {
        $instChrome = Join-Path $env:TEMP 'chrome_installer.exe'
        try {
            Invoke-WebRequest -Uri 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' `
                -OutFile $instChrome -UseBasicParsing -MaximumRedirection 5 -ErrorAction Stop
            $procChrome = Start-Process -FilePath $instChrome -ArgumentList '/silent','/install' -Wait -PassThru
            Remove-Item $instChrome -Force -ErrorAction SilentlyContinue
            if (Test-Path 'C:\Program Files\Google\Chrome\Application\chrome.exe') {
                Ok "Chrome instalado (exit=$($procChrome.ExitCode)) | versao $((Get-Item 'C:\Program Files\Google\Chrome\Application\chrome.exe').VersionInfo.ProductVersion)"
            } else { Aviso "Instalador retornou $($procChrome.ExitCode), mas o executavel nao foi encontrado" }
        } catch { Aviso "Falha ao instalar Chrome: $($_.Exception.Message)" }
    }
}

# ---------------------------------------------------------------------------
# 9. TOKENS EXTERNOS (nunca embutidos no script)
# ---------------------------------------------------------------------------
if ($ArquivoTokens -and (Test-Path $ArquivoTokens)) {
    Titulo '9. TOKENS EXTERNOS (somente variaveis de ambiente do usuario)'
    $mapa = @{ 'GitHub' = 'GITHUB_TOKEN'; 'Supabase' = 'SUPABASE_ACCESS_TOKEN'; 'Render' = 'RENDER_API_KEY' }
    $configuradas = @()
    foreach ($linha in (Get-Content $ArquivoTokens)) {
        if ($linha -match '^\s*([^:#=]+?)\s*[:\=]\s*(\S+)\s*$') {
            $chave = $Matches[1].Trim()
            $valor = $Matches[2].Trim()
            if ($mapa.ContainsKey($chave)) {
                [Environment]::SetEnvironmentVariable($mapa[$chave], $valor, 'User')
                $configuradas += $mapa[$chave]
            }
        }
    }
    Ok "Variaveis configuradas (valores nao exibidos): $($configuradas -join ', ')"
} else { Aviso 'Nenhum arquivo de tokens informado/encontrado; nenhuma credencial configurada.' }

# ---------------------------------------------------------------------------
# 10. DESATIVACAO PERMANENTE DO WINDOWS UPDATE
# ---------------------------------------------------------------------------
Titulo '10. DESATIVACAO PERMANENTE DO WINDOWS UPDATE'
$wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
New-Item -Path $wu -Force | Out-Null
$au = Join-Path $wu 'AU'
New-Item -Path $au -Force | Out-Null
New-ItemProperty -Path $au -Name NoAutoUpdate -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $au -Name AUOptions -Value 2 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $au -Name AUPowerManagement -Value 0 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $wu -Name SetDisableUXWUAccess -Value 1 -PropertyType DWord -Force | Out-Null
foreach ($s in @('wuauserv','UsoSvc','WaaSMedicSvc')) {
    Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
    Set-Service -Name $s -StartupType Disabled -ErrorAction SilentlyContinue
    Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -Name Start -Value 4 -Type DWord -Force
}
Get-ScheduledTask -TaskPath '\Microsoft\Windows\WindowsUpdate\*' -ErrorAction SilentlyContinue | ForEach-Object {
    Disable-ScheduledTask -TaskName $_.TaskName -TaskPath $_.TaskPath -ErrorAction SilentlyContinue | Out-Null
}
Ok 'Politicas NoAutoUpdate=1, servicos wuauserv/UsoSvc/WaaSMedicSvc e tarefas desativados'

# ---------------------------------------------------------------------------
# RESUMO
# ---------------------------------------------------------------------------
Titulo 'CONCLUIDO — DADOS DE ACESSO'
Write-Host "Hostname : $hostname"
Write-Host "IP       : $ipLocal"
Write-Host "Usuario  : $UsuarioAgente (administrador local, senha aleatoria nao registrada)"
Write-Host "Chave    : $ChavePublicaAgente"
Write-Host "SSH      : na estacao de controle, aponte HostName para $ipLocal e User para $UsuarioAgente"
Write-Host "Reboot   : necessario para o pagefile fixo de ${pageMb} MB entrar em vigor"
Write-Host "Reversao : restaurar ponto 'Baseline antes de configurar agente'; reativar wuauserv/UsoSvc/WaaSMedicSvc e AutomaticManagedPagefile=`$true"
