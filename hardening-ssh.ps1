# Executar remotamente via SSH no PC novo (win11-novo).
$ErrorActionPreference = 'Stop'
$config = 'C:\ProgramData\ssh\sshd_config'
$linhas = Get-Content $config

function Set-Diretiva([string[]]$texto, [string]$chave, [string]$valor) {
    $padrao = '^\s*#?\s*' + [regex]::Escape($chave) + '\s+.*$'
    $nova = "$chave $valor"
    $achou = $false
    $resultado = foreach ($l in $texto) {
        if ($l -match $padrao) {
            if (-not $achou) { $achou = $true; $nova } else { $null }
        } else { $l }
    }
    if (-not $achou) { $resultado += $nova }
    return @($resultado | Where-Object { $null -ne $_ })
}

$linhas = Set-Diretiva $linhas 'PubkeyAuthentication' 'yes'
$linhas = Set-Diretiva $linhas 'PasswordAuthentication' 'no'
$linhas = Set-Diretiva $linhas 'KbdInteractiveAuthentication' 'no'
[IO.File]::WriteAllLines($config, $linhas, [Text.Encoding]::ASCII)

Write-Host '--- Diretivas SSH ---'
Select-String -Path $config -Pattern 'PubkeyAuthentication','PasswordAuthentication','KbdInteractiveAuthentication' | ForEach-Object { $_.Line }

Write-Host '--- Regras de firewall na porta 22 ANTES ---'
$regras22 = Get-NetFirewallRule -Enabled True -Direction Inbound | ForEach-Object {
    $r = $_
    $pf = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r
    if ($pf.LocalPort -contains '22') {
        $af = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r
        [pscustomobject]@{ Name = $r.Name; DisplayName = $r.DisplayName; RemoteAddress = ($af.RemoteAddress -join ',') }
    }
}
$regras22 | Format-Table -AutoSize
foreach ($r in $regras22) {
    if ($r.RemoteAddress -contains '*') {
        Set-NetFirewallRule -Name $r.Name -Enabled False
        Write-Host "DESATIVADA regra ampla: $($r.Name)"
    }
}
Write-Host '--- Regras de firewall na porta 22 DEPOIS ---'
Get-NetFirewallRule -Enabled True -Direction Inbound | ForEach-Object {
    $r = $_
    $pf = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r
    if ($pf.LocalPort -contains '22') {
        $af = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r
        [pscustomobject]@{ Name = $r.Name; RemoteAddress = ($af.RemoteAddress -join ',') }
    }
} | Format-Table -AutoSize

Restart-Service sshd
Get-Service sshd | Format-Table Name, Status, StartType -AutoSize
