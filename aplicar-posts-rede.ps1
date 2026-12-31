$ErrorActionPreference = 'Continue'

Write-Host '=== POST 2024/07: SERVICOS DE DESCOBERTA DE REDE ==='
foreach ($s in @('FdpHost','FDResPub','NetBT','LanmanServer','Dnscache')) {
    if (Get-Service -Name $s -ErrorAction SilentlyContinue) {
        Set-Service -Name $s -StartupType Automatic -ErrorAction SilentlyContinue
        Start-Service -Name $s -ErrorAction SilentlyContinue
        $svc = Get-Service -Name $s
        Write-Host "  $s : $($svc.Status) / $($svc.StartType)"
    }
}

Write-Host '=== POST 2026/01: PORTAS SMB/NETBIOS (LAN) ==='
foreach ($r in @(
    @{ Nome='SMB-LAN-139-TCP'; Proto='TCP'; Porta=139 },
    @{ Nome='NetBIOS-LAN-137-UDP'; Proto='UDP'; Porta=137 },
    @{ Nome='NetBIOS-LAN-138-UDP'; Proto='UDP'; Porta=138 }
)) {
    if (-not (Get-NetFirewallRule -Name $r.Nome -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -Name $r.Nome -DisplayName "$($r.Nome) (LAN)" `
            -Direction Inbound -Protocol $r.Proto -LocalPort $r.Porta `
            -RemoteAddress '192.168.0.0/24' -Action Allow -Profile Any | Out-Null
        Write-Host "  criada: $($r.Nome) ($($r.Proto)/$($r.Porta))"
    }
}

Write-Host '=== POST 2026/01: DIAGNOSTICO POR CAMADAS ==='
Write-Host '  Configuracao SMB servidor:'
Get-SmbServerConfiguration | Select-Object RequireSecuritySignature, EnableSMB1Protocol, EnableSMB2Protocol, RejectUnencryptedAccess |
    Format-List | Out-String | Write-Host
Write-Host '  Compartilhamentos:'
Get-SmbShare | Where-Object { $_.Name -notmatch '\$$' } | Select-Object Name, Path | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "  Sessoes SMB ativas: $(@(Get-SmbSession -ErrorAction SilentlyContinue).Count)"
Write-Host "  Conexoes SMB de saida: $(@(Get-SmbConnection -ErrorAction SilentlyContinue).Count)"
Write-Host '  Ultimos eventos 4625 (falha de logon):'
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 2 -ErrorAction SilentlyContinue |
    ForEach-Object { Write-Host "    $($_.TimeCreated) id=$($_.Id)" }
Write-Host '  Cache de credenciais (cmdkey):'
cmdkey /list | Select-String 'Alvo|Target' | ForEach-Object { Write-Host "    $($_.Line.Trim())" }
