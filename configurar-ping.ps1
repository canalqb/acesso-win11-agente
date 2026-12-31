Write-Host '--- REGRAS ICMP ANTES ---'
$regras = @(Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match 'Echo|ICMP' })
$regras | Select-Object Name, DisplayName, Enabled, Profile | Format-Table -AutoSize
foreach ($r in $regras) {
    if ($r.Profile -match 'Private' -and -not $r.Enabled) { Enable-NetFirewallRule -Name $r.Name }
}
if (-not @($regras | Where-Object { $_.Enabled -and $_.Profile -match 'Private' }).Count) {
    New-NetFirewallRule -Name 'Permitir-Ping-Privado' -DisplayName 'Echo Request ICMPv4 (rede privada)' `
        -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -Profile Private | Out-Null
    Write-Host 'Criada regra Permitir-Ping-Privado'
}
Write-Host '--- REGRAS ICMP DEPOIS ---'
Get-NetFirewallRule -Direction Inbound -Enabled True | Where-Object { $_.DisplayName -match 'Echo|ICMP' } |
    Select-Object Name, DisplayName, Profile | Format-Table -AutoSize
