# Handoff de acesso remoto — PC novo (Windows 11)

Documento para permitir que este agente ou outro agente autorizado retome o controle do computador.
Nenhuma senha ou chave privada está gravada neste arquivo.

## 1. Máquinas envolvidas

| Papel | Nome | Sistema | IP | Observações |
|---|---|---|---|---|
| Estação de controle (onde este arquivo está) | `QB` | Windows 11 Pro, build 26300 | `192.168.0.2` (Wi-Fi) | Guarda a chave privada e os scripts |
| Alvo (PC recém-instalado) | `DESKTOP-6MJOMKA` | Windows 11 Home Single Language, build 26300 | `192.168.0.90` | Compaq 420 (`N14JP6-V2`), Pentium N3700, 4 GB RAM, SSD ADATA SU650 112 GB, MAC `30-95-87-2D-6E-F7` |

Ambas estão na rede `192.168.0.x`. O perfil de rede do alvo é **Público** (intencional: firewall mais restritivo).

## 2. Conexão SSH (pronto para uso)

Na estação `QB`, a entrada já existe em `C:\Users\Qb\.ssh\config`:

```text
Host win11-novo
    HostName 192.168.0.90
    User winadmin
    IdentityFile ~/.ssh/id_ed25519_win11
    IdentitiesOnly yes
    ServerAliveInterval 30
```

| Item | Valor |
|---|---|
| Comando de conexão | `ssh win11-novo` |
| Usuário | `winadmin` (conta local, membro do grupo **Administradores**) |
| Porta | TCP 22 |
| Chave privada (somente na estação `QB`) | `C:\Users\Qb\.ssh\id_ed25519_win11` — ACL restrita a `QB\Qb` + `SISTEMA` |
| Chave pública | `ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsuoxkNlYiWbGusPnn4mkocH7FVNjBbT1Hfd88qfXtP win11-setup@QB` |
| Fingerprint | `SHA256:hZSBbMWuOxVXuGi9z/ovif74g79DkeBrX11p8RNeRUA` |
| Autenticação por senha | **Desativada** no `sshd` (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`) |

Arquivos de chaves públicas no alvo (ACL apenas `SISTEMA` + `Administradores` ou o próprio `winadmin`):
- `C:\Users\winadmin\.ssh\authorized_keys`
- `C:\ProgramData\ssh\administrators_authorized_keys`

Teste rápido: `ssh -o BatchMode=yes win11-novo "whoami; hostname"`

## 3. Configuração do servidor SSH no alvo

- Recurso nativo: `OpenSSH.Server~~~~0.0.1.0` instalado (sem software de terceiros); serviço `sshd` em `Automatic` e `Running`.
- `C:\ProgramData\ssh\sshd_config`: `PubkeyAuthentication yes`, `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `AuthorizedKeysFile .ssh/authorized_keys`, bloco `Match Group administrators` apontando para `administrators_authorized_keys`.
- Shell padrão: `HKLM:\SOFTWARE\OpenSSH\DefaultShell = C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`.
- Firewall: regra `sshd-setup-qb` (inbound TCP 22, **somente origem `192.168.0.2`**). Regra ampla `OpenSSH-Server-In-TCP` foi **desativada**.

### Senha local de `winadmin`
A senha foi escolhida e digitada pelo usuário durante a instalação e **apareceu na conversa original**. Por isso **não é reproduzida aqui** — gravá-la em texto puro criaria uma segunda exposição e ela não é necessária, pois o acesso remoto é exclusivamente por chave. Se o usuário quiser rotacioná-la no alvo (recomendado):

```powershell
net user winadmin *
```

## 4. Como executar comandos e scripts remotamente

Comando direto:
```powershell
ssh win11-novo 'Get-Service sshd'
```

Executar um script local no alvo via stdin (padrão usado nesta sessão, evita problemas de aspas):
```powershell
Get-Content 'C:\Users\Qb\Desktop\acesso\aplicar-otimizacoes.ps1' -Raw |
    ssh win11-novo "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command -"
```

Copiar arquivo:
```powershell
scp 'C:\Users\Qb\Desktop\acesso\arquivo.ps1' 'win11-novo:C:\Temp\arquivo.ps1'
```

**Limitação importante:** o `sshd` do Windows inicia processos na **Sessão 0**, onde a API COM do Windows Update (`CreateUpdateDownloader` / `CreateUpdateInstaller`) retorna `0x80070005 (E_ACCESSDENIED)` mesmo com token de administrador. Para instalar drivers/updates do WU, registre uma tarefa agendada temporária rodando como o usuário do console (`DESKTOP-6MJOMKA\PS2_PC`) com `-LogonType Interactive -RunLevel Highest`, inicie-a, aguarde e remova-a ao fim. Padrão que funcionou:

```powershell
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "C:\Temp\acesso-drivers\instalar-drivers.ps1"'
$principal = New-ScheduledTaskPrincipal -UserId 'DESKTOP-6MJOMKA\PS2_PC' -LogonType Interactive -RunLevel Highest
Register-ScheduledTask -TaskName 'Acesso_InstalarDrivers' -Action $action -Principal $principal -Force
Start-ScheduledTask -TaskName 'Acesso_InstalarDrivers'
# conferir: Get-ScheduledTaskInfo -TaskName 'Acesso_InstalarDrivers'
```

## 5. Scripts locais em `C:\Users\Qb\Desktop\acesso`

| Arquivo | Função |
|---|---|
| `setup-ssh-alvo.ps1` | Instalação do OpenSSH Server + chave + firewall no alvo (usado uma vez no console do alvo) |
| `inventario-inicial.ps1` | Inventário somente leitura: sistema, discos, apps, drivers, pagefile, rede |
| `inventario-detalhes.ps1` | Inventário somente leitura: BIOS/OEM, Appx, versões de drivers, serviços, tarefas |
| `checagem-drivers.ps1` | Hardware IDs, controlador de vídeo e estados de suspensão |
| `buscar-drivers-wu.ps1` | Consulta somente leitura de drivers oferecidos pelo Windows Update |
| `aplicar-drivers.ps1` | Instala os 2 drivers assinados mais novos (GPU + Wi-Fi), ignora Bluetooth downgrade |
| `aplicar-otimizacoes.ps1` | Memória virtual, serviços, OneDrive, capacidades, hibernação e efeitos visuais |
| `hardening-ssh.ps1` | Desativa senha e regra ampla de firewall no `sshd` |
| `config-servicos.ps1` | Desativa `DiagTrack`/`DoSvc`/`SysMain` (executada como `SYSTEM` via tarefa agendada) |
| `verificacao-final.ps1` / `verificacao-restante.ps1` / `verificacao-capacidades.ps1` | Conferência pós-reinício de todos os critérios |
| `avaliar-posts.ps1` / `limpar-cache-wu.ps1` | Medição de temporários/lixeira e limpeza segura do cache do Windows Update |
| `CONTROLE-REMOTO.md` | Este handoff |

## 5.1 Resultado final verificado (após reinício em 30/12/2026, 22:56:52)

| Critério | Evidência | Resultado |
|---|---|---|
| Drivers assinados e sem falhas | GPU `20.19.15.4549`, Wi-Fi `1030.45.422.2022`, Bluetooth `1.5.1012.3`; `Win32_PnPEntity` com `ConfigManagerErrorCode != 0`: **0** | PASS |
| Memória virtual | `AutomaticManagedPagefile=False`; `inicial=6144`, `máxima=6144`, `alocado=6144 MB`; `CommitLimite=9,66 GB`, `CommitAgora=1,5 GB` | PASS |
| Serviços | `DiagTrack` e `SysMain`: `Stopped/Disabled`; `DoSvc`: protegido, volta `Automatic` | PASS (com ressalva) |
| Início automático | `OneDriveSetup` ausente do `Run`; `OneDrive Startup Task`: `Disabled` | PASS |
| Hibernação | `powercfg /a`: "A hibernação não foi habilitada", Inicialização Rápida indisponível | PASS |
| Efeitos visuais | `EnableTransparency=0`, `TaskbarAnimations=0`, `MinAnimate=0` | PASS |
| SSH e firewall | `sshd Running/Automatic`, `PasswordAuthentication no`, `PubkeyAuthentication yes`, regra ampla `Enabled=False`, `sshd-setup-qb Enabled=True` origem `192.168.0.2`, rede `Public/Internet` | PASS |
| Capacidades opcionais | `Language.Handwriting~~~pt-BR~0.0.1.0`, `Language.OCR~~~pt-BR~0.0.1.0` e `Media.WindowsMediaPlayer~~~~0.0.12.0`: `Não Está Presente`; `OpenSSH.Server~~~~0.0.1.0`: `Instalado` | PASS |

**Nota sobre o reinício:** o primeiro `shutdown /r` ficou bloqueado porque `TrustedInstaller`/`TiWorker` estava concluindo serviços pendentes do Windows Update (`ReturnValue 1115` = desligamento em andamento). Não interrompa `TiWorker` à força; basta aguardar a conclusão e o reboot acontecer. Após o reboot, o pagefile de 6144 MB entrou em vigor imediatamente.

## 6. Alterações aplicadas e reversão

| Alteração | Antes | Depois | Reversão |
|---|---|---|---|
| Driver Intel HD Graphics (`PCI\VEN_8086&DEV_22B1`) | `20.19.15.4531` | `20.19.15.4549` (assinado WU) | Gerenciador de Dispositivos → Reverter Driver |
| Driver Realtek RTL8723B Wi-Fi (`USB\VID_0BDA&PID_B720&MI_02`) | `1030.38.712.2019` | `1030.45.422.2022` (assinado WU) | Gerenciador de Dispositivos → Reverter Driver |
| Bluetooth Realtek | `1.5.1012.3` | inalterado (WU oferecia `1.5.1009.3`, downgrade) | — |
| Memória virtual | Automática, 1408 MB, commit 3,05 / 5,03 GB | Manual fixa `6144 / 6144 MB` em `C:\pagefile.sys` | `Set-CimInstance Win32_ComputerSystem -Property @{AutomaticManagedPagefile=$true}` |
| `DiagTrack`, `SysMain` | `Automatic` / `Running` | `Disabled` / parados | `Set-Service <nome> -StartupType Automatic; Start-Service <nome>` |
| `DoSvc` (Otimização de Entrega) | `Automatic` / `Running` | **Protegido pelo Windows**: chegou a ser parado, mas o sistema mantém `Automatic` e o religa no boot | não forçar alteração de serviço protegido |
| Início do OneDrive | `OneDriveSetup` no Run + tarefa ativa | chave removida + tarefa desativada | `Enable-ScheduledTask -TaskName 'OneDrive Startup Task*'` |
| Capacidades opcionais | Manuscrita pt-BR, OCR pt-BR, Windows Media Player | removidas | `Add-WindowsCapability -Online -Name <nome>` |
| Hibernação / Inicialização Rápida | ativas (`hiberfil.sys` ~1,5 GB) | `powercfg /h off` | `powercfg /h on` |
| Efeitos visuais | transparência e animações ativas | desativadas (ClearType preservado) | `EnableTransparency=1`, `TaskbarAnimations=1`, `MinAnimate=1` |

**Decisão preservada:** `Spooler` e `WSearch` continuam ativos para não perder "Imprimir para PDF" nem a busca do sistema; `WinDefend` permanece ativo. Perfil de rede `Public` mantido por segurança.

**Nota sobre a GPU:** a Intel encerrou o suporte ao Braswell em 15/06/2024 (drivers 15.40/45.x com vulnerabilidades conhecidas, certificados apenas até Windows 10). Não há driver oficial Windows 11 para o Pentium N3700; mantém-se o mais recente assinado pelo Windows Update e evitam-se utilitários de terceiros do tipo "driver booster".

## 6.1 Ações extras (derivadas dos posts CanalQb)

- **Ponto de restauração criado:** `Baseline apos otimizacoes de acesso` (30/12/2026), após `Enable-ComputerRestore -Drive 'C:\'`. Antes disso não existia nenhum ponto (`vssadmin list shadowstorage` vazio).
- **Cache do Windows Update limpa:** `C:\Windows\SoftwareDistribution\Download` de **700,5 MB → 0 MB** (com `wuauserv` parado e `TiWorker` ausente); espaço livre em `C:` passou de 79,80 GB para **80,49 GB**.
- `TEMP` do usuário, `C:\Windows\Temp` e Lixeira já estavam em **0 MB**; SSD `ADATA SU650` com `HealthStatus = Healthy`.

### Avaliação dos posts do CanalQb (2023 VBS e 2022 Win-10-Smart-Debloat)

| Item do post | Veredito para este PC | Motivo com evidência |
|---|---|---|
| VBS: desinstalar Cortana/OneDrive via `Win32_Product` | **NÃO aplicar** | `Win32_Product` reconfigura todos os pacotes MSI (lento e arriscado, desaconselhado pela Microsoft) e Cortana/OneDrive no Windows 11 são AppX/sistema, não MSI. Cortana nem existe neste build; o startup do OneDrive já foi desativado. |
| VBS: apagar `C:\$Recycle.Bin` por WMI | **NÃO aplicar** | Lixeira em 0 MB; `Win32_Directory.Delete` pode corromper ACLs da lixeira. |
| VBS: "limpar temporários" | **Já atendido** | O VBS não limpava nada (comentário admite que precisa PowerShell); `TEMP` e `Windows\Temp` já estavam em 0 MB; a limpeza útil era o cache do WU (feita acima). |
| `Win-10-Smart-Debloat` (`cb.run/jJE8`, `Win10ScriptGUI.ps1`) | **NÃO aplicar** | Script comunitário de Windows 10 baixado por encurtador, sem assinatura, que altera dezenas de serviços/AppX. Neste Windows 11 Home build 26300 já enxuto, traz risco de quebrar SSH, Wi-Fi e Windows Update sem ganho mensurável. |
| `Set-ExecutionPolicy Unrestricted -Scope CurrentUser -Force` | **NÃO aplicar** | Afrouxa a política globalmente; nesta sessão usamos `Bypass` apenas no processo (`Process = Bypass`), sem alterar `CurrentUser`/`LocalMachine`. |
| CCleaner / IObit Advanced SystemCare (citados no post) | **NÃO aplicar** | São exatamente o tipo de ferramenta supérflua que o usuário pediu para evitar. |
| Ponto de restauração + manter Windows Update + checar saúde do disco | **Aplicado / já atendido** | Ponto criado agora; drivers atualizados via WU; SSD `Healthy`. |

## 7. Regras de segurança para quem usar este handoff

- Nunca reativar `PasswordAuthentication` no `sshd`; manter a porta 22 restrita a `192.168.0.2`.
- Não copiar a chave privada nem senhas para arquivos de texto ou repositórios.
- Testes e alterações somente neste ambiente controlado, mediante autorização do usuário.
- Após alterações de drivers/memória, validar com `Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0` (esperado: vazio) e `Get-CimInstance Win32_PageFileUsage`.
