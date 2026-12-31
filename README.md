# Configurar OpenCode e Otimizar Windows 11

> **Feito com Master Rules Claude v9.6** · Versão 1.0 · Atualizado em 31/12/2026 · Idioma: pt-BR

## TL;DR

- Um único script PowerShell eleva um Windows 11 recém-instalado a estação controlável por OpenCode ou outro agente, via OpenSSH nativo e chave pública, sem senha no arquivo.
- O mesmo script aplica o conjunto de otimizações validado em hardware real de 4 GB de RAM: pagefile fixo de 6144 MB (limite de commit de 5,03 GB para 9,66 GB), 2 drivers assinados, serviços e capacidades desnecessárias desativados e Windows Update bloqueado de forma permanente.
- O acesso SMB anônimo para qualquer dispositivo da rede exige dois lados: o servidor aceita sessão nula e o cliente Windows 11 precisa de `-ModoCliente` mais reinício, por imposição da Microsoft desde fevereiro de 2025.

> **Nota Técnica:** Scripts e automações têm fins exclusivamente educacionais e operam em ambiente controlado, mediante autorização do proprietário. O repositório não contém senhas, tokens nem chaves privadas. O diretório `leitura_nuncacomitar/` está excluído por `.gitignore` e nunca deve ser versionado.

## Quais são as soluções rápidas para os problemas mais comuns?

| Sintoma | Correção imediata | Detalhe |
|---|---|---|
| `O serviço sshd não foi encontrado` | Repetir `Add-WindowsCapability` e conferir `State = Installed` | Primeira instalação pode não registrar o serviço |
| `Bad permissions ... private key` | Grantear a chave privada por SID do usuário, não por nome curto | `icacls` com nome curto cria principal inválido no Windows SSH |
| `E_ACCESSDENIED` ao instalar drivers | Rodar a instalação via tarefa agendada interativa | SSH executa na Sessão 0, onde a API COM do Windows Update bloqueia instalação |
| `A senha do usuário deve ser alterada antes da entrada` | Aplicar `-ModoCliente` no cliente Windows 11 e reiniciar | Cliente bloqueia sessão anônima por padrão desde o patch de fevereiro de 2025 |
| `O sistema está sendo desligado.(1115)` | Aguardar `TiWorker`/`TrustedInstaller` concluir | Serviço de manutenção retém o desligamento |

## O que o script faz e em qual ordem?

O arquivo `configurar-agente-e-otimizar-windows.ps1` é autossuficiente e executa dez fases encadeadas, começando por um ponto de restauração e terminando no bloqueio permanente do Windows Update. A ordem não é arbitrária: drivers assinados são instalados **antes** de desativar o Windows Update, e a chave pública é gravada **antes** de travar as permissões dos arquivos de autorização. Cada fase imprime evidência de resultado e a fase final exibe hostname, IP, usuário e comando de conexão, sem expor nenhum segredo.

| Parâmetro | Padrão | Efeito |
|---|---|---|
| `-ControleIp` | `192.168.0.2` | Único endereço autorizado na porta TCP 22 |
| `-UsuarioAgente` | `winadmin` | Conta local de administrador criada com senha aleatória não registrada |
| `-ArquivoTokens` | vazio | Caminho opcional para `meustokens.txt`; lido em tempo de execução |
| `-NomeCompartilhamento` | `ps2` | Nome usado apenas se `-CriarCompartilhamentoPs2` for informado |
| `-CriarCompartilhamentoPs2` | desligado | Cria a pasta na Área de Trabalho e publica o compartilhamento anônimo |
| `-ModoCliente` | desligado | Configura somente o cliente SMB para aceitar sessão anônima |
| `-PularDrivers` | desligado | Ignora a fase de drivers do Windows Update |
| `-PularChrome` | desligado | Ignora a instalação silenciosa do Google Chrome |
| `-PularDebloat` | desligado | Ignora a fase `Win11Debloat -Silent` |
| `-DebloatCache` | `%LOCALAPPDATA%\agente\Win11DebloatCache` | Pasta do motor offline, reutilizável sem internet |
| `-SemBloqueioDeTela` | desligado | Monitor e suspensão nunca desligam (AC e bateria); **não** desativa a exigência de senha |
| `-ManterHibernacao` | desligado | Preserva `hiberfil.sys` e Inicialização Rápida |
| `-LimparComponentStore` | desligado | Executa `StartComponentCleanup` do DISM, mais lento |

### Etapa 1: preparar a estação de controle

1. **Ação exata:** mantenha a chave privada `C:\Users\Qb\.ssh\id_ed25519_win11` na estação de controle e a chave pública correspondente no script. A chave pública embutida é `ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsuoxkNlYiWbGusPnn4mkocH7FVNjBbT1Hfd88qfXtP win11-setup@QB`.
2. **O que faz:** o script autoriza somente essa chave no computador alvo; a chave privada nunca sai da estação de controle e recebe ACL restrita ao SID do usuário atual e `SISTEMA`.
3. **Por que é necessário:** autenticação por senha é desativada no `sshd` (`PasswordAuthentication no` e `KbdInteractiveAuthentication no`), eliminando tentativas de força bruta e a necessidade de guardar senha em arquivo.
4. **Resultado esperado:** `ssh -o BatchMode=yes win11-novo "whoami"` retorna o usuário do agente sem solicitar nada.
5. **Erro comum:** reutilizar o nome curto do usuário em `icacls /grant` gera um principal `QB\` que o OpenSSH rejeita; sempre usar o SID retornado por `[Security.Principal.WindowsIdentity]::GetCurrent().User.Value`.

### Etapa 2: executar no computador alvo

1. **Ação exata:** abra o PowerShell como Administrador no computador que deseja controlar e rode `.\configurar-agente-e-otimizar-windows.ps1 -ControleIp 192.168.0.2 -ArquivoTokens '.\leitura_nuncacomitar\meustokens.txt'`. Se não houver arquivo de tokens naquela máquina, omita o parâmetro; o script apenas avisa e segue.
2. **O que faz:** cria ponto de restauração, instala e verifica `OpenSSH.Server~~~~0.0.1.0`, cria a conta de agente com senha aleatória, instala a chave nos dois arquivos de autorização do Win32-OpenSSH, endurece o `sshd`, libera ping, atualiza drivers assinados, ajusta memória virtual, serviços, capacidades, interface e limpeza, aplica tokens como variáveis de ambiente do usuário e desativa o Windows Update.
3. **Por que é necessário:** um Windows 11 recém-instalado tem gestão automática de pagefile pequena para 4 GB de RAM, serviços de telemetria e recursos opcionais que consomem recursos sem uso, e Windows Update capaz de reiniciar a máquina durante uma sessão de agente.
4. **Resultado esperado:** ao final, o script imprime um bloco `CONCLUIDO — DADOS DE ACESSO` com hostname, IP, usuário e chave pública; um reinício é necessário para o pagefile fixo entrar em vigor.
5. **Erro comum:** o primeiro `Add-WindowsCapability` pode retornar sem instalar de fato; o script repete até três vezes e usa `DISM /RestoreHealth` antes de decidir que falhou.

### Etapa 3: liberar `\\IP\ps2` para qualquer dispositivo sem login

1. **Ação exata:** no computador que **compartilha** a pasta, rode com `-CriarCompartilhamentoPs2` (aplica `Set-SmbServerConfiguration -RequireSecuritySignature $false -Force` e reinicia `LanmanServer`); em cada cliente Windows 11 que abrirá o caminho, rode `.\configurar-agente-e-otimizar-windows.ps1 -ModoCliente`, que reinicia `LanmanWorkstation`. **Não é necessário reiniciar o Windows.**
2. **O que faz:** no servidor, `RequireSecuritySignature=$false`, `RestrictNullSessAccess=0`, `NullSessionShares=ps2`, `EveryoneIncludesAnonymous=1`, `RestrictAnonymous=0`, firewall TCP 445/139/137/138 restrito a `192.168.0.0/24`, `Todos` com Controle Total na pasta e no compartilhamento, e conta `Convidado` (`Guest`, RID 501) habilitada sem senha conforme método 2 do post — `ForceGuest` permanece `0` para não rebaixar o administrador local usado pelo SSH. No cliente, perfil Privado, `Set-SmbClientConfiguration -EnableInsecureGuestLogons $true`, `Set-SmbClientConfiguration -RequireSecuritySignature $false` e `AllowInsecureGuestAuth=1` nas três chaves (`LanmanWorkstation\Parameters`, `Policies\...\LanmanWorkstation` e `WOW6432Node\Policies\...\LanmanWorkstation`).
3. **Por que é necessário:** desde a build 24H2 o Windows 11 ativa SMB Signing obrigatório e, desde a build 25267, bloqueia logons de convidado. O servidor rejeita sessão anônima não assinada e o cliente rejeita responder sem as três chaves de política — os dois lados precisam ser ajustados.
4. **Resultado esperado:** digitar `\\192.168.0.4\ps2` abre a pasta diretamente, permitindo criar, editar, renomear e excluir, sem tela de login, sem senha e sem habilitar `Guest`. Dispositivos não Windows na mesma rede acessam sem ajuste adicional.
5. **Erro comum:** `LanmanWorkstation` pode ficar preso em `Aguardando que o serviço seja parado` se houver conexões SMB abertas. Limpe primeiro com `net use * /delete /y` e `Get-SmbConnection | Remove-SmbConnection -Force`, e então reinicie o serviço com `sc.exe stop LanmanWorkstation` seguido de `Start-Service LanmanWorkstation`.

### Etapa 2.1: debloat automático com preservação de TRIM e senha ao retornar

O script baixa o motor oficial `Win11Debloat` do repositório `Raphire/Win11Debloat` para `%LOCALAPPDATA%\agente\Win11DebloatCache` (o ZIP oficial extrai para uma subpasta versionada, localizada recursivamente) e executa em modo silencioso com `-RunDefaults`, `-DisableTelemetry`, `-DisableBing`, `-DisableCopilot`, `-DisableRecall`, `-DisableWidgets`, `-DisableStartRecommended`, `-DisableDeliveryOptimization` e `-ShowKnownFileExt`, entre outros. O cache permanece para execuções offline, reproduzindo o pacote descrito no post [Remova 84 apps de bloatware do Windows com 1 clique](https://www.canalqb.com.br/2026/09/remova-84-apps-de-bloatware-do-windows.html).

Logo após o debloat, o script **reafirma as salvaguardas**: `DisableDeleteNotify=0`, tarefa `ScheduledDefrag` habilitada (TRIM do SSD preservado), `SysMain` fixado em `Start=4` no registro, `Page Combining` desativado e **exigência de senha ao retornar obrigatoriamente ativada** (`ACSettingIndex=1`, `DCSettingIndex=1`, `ScreenSaverIsSecure=1`, `ScreenSaveActive=1`, `ScreenSaveTimeOut=900`). Mesmo com `-SemBloqueioDeTela`, a exigência de senha permanece ligada; para que ela realmente solicite credencial, a conta do usuário precisa ter senha definida (`net user <usuario> *`), pois contas sem senha não geram prompt.

## Quais resultados foram medidos no computador de referência?

O computador usado para validar o script foi um Compaq 420 com Pentium N3700, 4 GB de RAM (3,66 GB utilizáveis), SSD ADATA SU650 de 112 GB e Windows 11 Home Single Language build 26300. A tabela registra evidências coletadas antes e depois das alterações, todas reproduzíveis com os comandos do script.

| Critério | Antes | Depois | Evidência |
|---|---|---|---|
| Driver Intel HD Graphics (`PCI\VEN_8086&DEV_22B1`) | `20.19.15.4531` | `20.19.15.4549` | `Win32_PnPSignedDriver`, assinado pelo Windows Update |
| Driver Realtek RTL8723B (`USB\VID_0BDA&PID_B720&MI_02`) | `1030.38.712.2019` | `1030.45.422.2022` | `Win32_PnPSignedDriver`, assinado pelo Windows Update |
| Dispositivos com erro | 0 | 0 | `Win32_PnPEntity` com `ConfigManagerErrorCode != 0` |
| Memória virtual | Automática, 1408 MB, commit 3,05 / 5,03 GB | Fixa 6144 / 6144 MB, commit 1,50 / 9,66 GB | `Win32_PageFileSetting` e `Win32_PageFileUsage` após reinício |
| Cache do Windows Update | 700,5 MB | 0 MB | `C:\Windows\SoftwareDistribution\Download` |
| Ponto de restauração | nenhum | `Baseline antes de configurar agente` | `Get-ComputerRestorePoint` |
| Windows Update | ativo | `NoAutoUpdate=1`, `wuauserv`/`UsoSvc`/`WaaSMedicSvc` em `Start=4` | Políticas e registro de serviços |

Três decisões foram preservadas deliberadamente: `Spooler` continua ativo para manter "Imprimir para PDF", `WSearch` permanece disponível para a busca do sistema e `WinDefend` não é desativado. O `DoSvc` é um serviço protegido que o Windows religa no boot; por isso o script configura `DODownloadMode=0` para desativar apenas o P2P de entrega, sem forçar o serviço.

### Etapa 2.2: Google Chrome

O script verifica `C:\Program Files\Google\Chrome\Application\chrome.exe` e, se ausente, baixa o instalador oficial silencioso `https://dl.google.com/chrome/install/latest/chrome_installer.exe` e executa `/silent /install`, removendo o instalador ao final. A fase roda depois da limpeza de temporários e pode ser desativada com `-PularChrome`.

## Erros e Soluções

### `O serviço sshd não foi encontrado`

**Causa:** `Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0'` pode retornar sem registrar o serviço na primeira execução, deixando apenas `OpenSSH.Client` instalado. O sintoma aparece quando `Set-Service sshd` roda em sequência sem conferência do estado do recurso.

**Solução:** consultar `Get-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Select-Object State`, repetir a instalação e, se necessário, reparar com `dism /Online /Cleanup-Image /RestoreHealth` antes de tentar de novo. O script automatiza esse ciclo por até três tentativas.

**Prevenção:** nunca encadear `Set-Service sshd` sem validar `State = Installed` e `Get-Service sshd` antes.

### `Permission denied (publickey)` e `Bad permissions ... QB\`

**Causa:** conceder permissão da chave privada com `icacls /grant "$env:USERNAME:F"` cria um principal sem nome resolvível (`QB\`) que o OpenSSH do Windows considera acesso aberto e ignora; no lado do servidor, a ausência da chave em `administrators_authorized_keys` ou ACL com herança também provoca recusa.

**Solução:** gravar a chave pública antes de travar ACL, remover herança com `/inheritance:r` e conceder apenas `*<SID-do-usuario>:F` e `*S-1-5-18:F` na chave do usuário, além de `*S-1-5-32-544:F` e `*S-1-5-18:F` em `C:\ProgramData\ssh\administrators_authorized_keys`.

**Prevenção:** resolver sempre SIDs por `[Security.Principal.WindowsIdentity]::GetCurrent().User.Value` e `Get-LocalUser`, nunca por nome curto.

### `Add-LocalGroupMember` falha silenciosamente no Windows em português

**Causa:** o grupo embutido se chama `Administradores` em pt-BR e `Administrators` em inglês. Usar `-Group 'Administrators' -ErrorAction SilentlyContinue` não adiciona o usuário e esconde o erro, fazendo o `sshd` ignorar `administrators_authorized_keys`.

**Solução:** resolver o nome real por `Get-LocalGroup -SID 'S-1-5-32-544'` e usar esse nome em `Add-LocalGroupMember`, sem `-ErrorAction SilentlyContinue`.

**Prevenção:** identificar grupos e contas embutidos sempre por SID, independentemente do idioma do sistema.

### `Acesso negado. (Exceção de HRESULT: 0x80070005 (E_ACCESSDENIED))`

**Causa:** processos iniciados pelo `sshd` do Windows rodam na Sessão 0. A API COM `Microsoft.Update.Session` permite consulta, mas bloqueia `CreateUpdateDownloader` e `CreateUpdateInstaller` nessa sessão mesmo com token de administrador.

**Solução:** gravar o worker de drivers em `%TEMP%`, registrar uma tarefa agendada temporária como o usuário do console com `-LogonType Interactive -RunLevel Highest`, aguardar `LastTaskResult` diferente de `267009` e remover a tarefa ao final.

**Prevenção:** detectar `(Get-Process -Id $PID).SessionId -eq 0` e alternar automaticamente para tarefa agendada interativa.

### `New-SmbShare : Não foi feito mapeamento entre os nomes de conta e as identidades de segurança`

**Causa:** a conta local referenciada em `-FullAccess` não existe porque `cmd.exe /c "net user $u "" /add"` perdeu as aspas vazias ao passar pelo PowerShell, gerando `Não foi possível localizar o nome de usuário` (erro 2221).

**Solução:** criar contas sem senha com `New-LocalUser -Name <nome> -NoPassword` (sem combinar com `-PasswordNeverExpires`, pois os conjuntos de parâmetros são ambíguos) e conceder `Todos` por SID `*S-1-1-0` no compartilhamento e na pasta.

**Prevenção:** validar `Get-LocalUser` antes de chamar `New-SmbShare` e usar SIDs para permissões universais.

### `A senha do usuário deve ser alterada antes da entrada` ou `Nome de usuário ou senha incorretos`

**Causa:** o cliente Windows 11 build 25267 ou superior bloqueia credenciais de convidado e sessão anônima por padrão desde fevereiro de 2025, enviando as credenciais da sessão local (`QB\Qb`) mesmo com `NullSessionShares` configurado no servidor, `Guest` desativado e `Todos` com Controle Total.

**Solução:** aplicar `-RequireSecuritySignature $false` no servidor (`Set-SmbServerConfiguration`) e executar `-ModoCliente` no computador que abre o caminho (`EnableInsecureGuestLogons=$true`, `RequireSecuritySignature=$false` e `AllowInsecureGuestAuth=1` nas três chaves de registro), reiniciando apenas `LanmanServer` no host e `LanmanWorkstation` no cliente, após limpar `net use * /delete /y`. `\\192.168.0.4\ps2` abre sem login e sem reboot.

**Prevenção:** documentar que acesso anônimo SMB em Windows 11 24H2 ou superior exige ajuste de assinatura e política nos dois lados; não tentar resolver apenas no servidor nem habilitar `Guest`.

### `O sistema está sendo desligado.(1115)` ao reiniciar

**Causa:** `TrustedInstaller` e `TiWorker` permanecem em `StopPending` durante serviços pendentes do Windows Update e retêm a transição de desligamento.

**Solução:** aguardar a conclusão do `TiWorker` sem interrompê-lo à força e repetir o reinício; quando necessário, `shutdown /r /t 0 /f` após o termo do serviço.

**Prevenção:** executar a fase de drivers antes de outras reinicializações e não matar `TiWorker` durante manutenção do component store.

### `Não foi possível localizar o caminho HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU`

**Causa:** `New-Item -Force` falha ao criar o sub-chave `AU` quando o pai `WindowsUpdate` ainda não existe, fazendo `New-ItemProperty` reportar caminho inexistente.

**Solução:** criar primeiro `HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`, depois `Join-Path $wu 'AU'`, e só então gravar `NoAutoUpdate=1`, `AUOptions=2`, `AUPowerManagement=0` e `SetDisableUXWUAccess=1`.

**Prevenção:** sempre criar a hierarquia de chaves de política de cima para baixo antes de gravar valores.

## Perguntas frequentes

### O script grava alguma senha ou token no repositório?

Não. A senha da conta de agente é gerada com `RandomNumberGenerator` em tempo de execução e nunca é impressa nem gravada. A chave embutida é apenas a chave **pública** SSH, que não concede acesso sem a chave privada correspondente na estação de controle. Os tokens lidos por `-ArquivoTokens` são aplicados somente como variáveis de ambiente do usuário, sem exibir valores, e o diretório `leitura_nuncacomitar/` está excluído por `.gitignore`.

### Por que o Windows Update é desativado por último?

Porque a fase de drivers depende do catálogo oficial assinado do Windows Update para obter as versões mais recentes compatíveis com o hardware, evitando instaladores de terceiros. Depois que os drivers são aplicados e filtrados contra downgrades, o script grava as políticas `NoAutoUpdate=1`, desativa `wuauserv`, `UsoSvc` e `WaaSMedicSvc` com `Start=4` e desabilita as tarefas agendadas da pasta `\Microsoft\Windows\WindowsUpdate`. A desativação é permanente até reversão manual.

### Como reverto todas as alterações?

O script cria um ponto de restauração chamado `Baseline antes de configurar agente` antes de qualquer mudança. Para voltar, restaure esse ponto ou execute manualmente: `Set-CimInstance Win32_ComputerSystem -Property @{AutomaticManagedPagefile=$true}`, `Set-Service <servico> -StartupType Automatic` para `wuauserv`, `UsoSvc`, `WaaSMedicSvc`, `DiagTrack` e `SysMain`, `powercfg /h on`, `Enable-ScheduledTask -TaskName 'OneDrive Startup Task*'` e `Add-WindowsCapability -Online -Name <capacidade>` para as removidas. Drivers podem ser revertidos pelo Gerenciador de Dispositivos.

### Por que o `pagefile.sys` fica fixo em 6144 MB em vez de automático?

Em máquinas com 4 GB de RAM, o Windows define inicialmente cerca de 1408 MB e expansão dinâmica. Isso provoca redimensionamento do arquivo e fragmentação em SSD durante picos de commit. O valor fixo de 1,5 vez a RAM elimina o redimensionamento e elevou o limite de commit de 5,03 GB para 9,66 GB no computador de referência, sem consumir espaço excessivo em um SSD com dezenas de GB livres. Em máquinas com mais RAM, o script calcula o valor proporcionalmente, limitado a 16384 MB.

### Todo dispositivo da rede consegue abrir o compartilhamento sem fazer nada?

Dispositivos não Windows e clientes compatíveis com sessão nula acessam `\\IP\ps2` assim que o servidor estiver configurado. Clientes Windows 11 modernos exigem a configuração única de `-ModoCliente` e a reinicialização do serviço `LanmanWorkstation`, por decisão da Microsoft de bloquear logons de convidado desde 2025. Sem esse ajuste no cliente, o Windows insiste em autenticar com a conta local da máquina e exibe senha, independentemente das permissões do servidor.

## Fontes e Referências

- Microsoft Learn — [Enable insecure guest logons in SMB2 and SMB3](https://learn.microsoft.com/en-us/windows-server/storage/file-server/enable-insecure-guest-logons-smb2-and-smb3), consultado em 31/12/2026.
- Microsoft Learn — [Install OpenSSH for Windows](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_install_firstuse), consultado em 30/12/2026.
- Microsoft Learn — [Set-SmbClientConfiguration](https://learn.microsoft.com/en-us/powershell/module/smbshare/set-smbclientconfiguration), consultado em 31/12/2026.
- Intel — [Intel Graphics Driver for Windows 15.40 (Braswell)](https://www.intel.com/content/www/us/en/download/18369/intel-graphics-driver-for-windows-15-40.html), consultado em 30/12/2026.
- Microsoft Learn — [Win32_Product class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-product), consultado em 30/12/2026.
- @CanalQb — [Compartilhamento Windows 11: Corrija Credenciais e SMB 2026](https://www.canalqb.com.br/2024/12/comaprtilhamento-resolvendo-problemas.html), consultado em 31/12/2026.
- @CanalQb — [Remova 84 apps de bloatware do Windows com 1 clique](https://www.canalqb.com.br/2026/09/remova-84-apps-de-bloatware-do-windows.html), consultado em 31/12/2026.
- Raphire — [Win11Debloat (CLI e parâmetros oficiais)](https://github.com/Raphire/Win11Debloat/wiki/Command%E2%80%90line-Interface), consultado em 31/12/2026.
