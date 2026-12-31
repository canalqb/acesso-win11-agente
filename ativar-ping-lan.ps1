foreach ($n in @('FPS-ICMP4-ERQ-In','FPS-ICMP4-ERQ-In-V2','CoreNet-Diag-ICMP4-EchoRequest-In')) {
    $r = Get-NetFirewallRule -Name $n -ErrorAction SilentlyContinue
    if ($r) { Write-Host "$n antes: Enabled=$($r.Enabled) Profile=$($r.Profile)" }
}
Enable-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In' -ErrorAction SilentlyContinue
Enable-NetFirewallRule -Name 'CoreNet-Diag-ICMP4-EchoRequest-In' -ErrorAction SilentlyContinue
if (-not (Get-NetFirewallRule -Name 'Permitir-Ping-LAN' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'Permitir-Ping-LAN' -DisplayName 'Permitir Ping ICMPv4 (LAN)' `
        -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -RemoteAddress '192.168.0.0/24' -Profile Any | Out-Null
}
Write-Host '--- ESTADO FINAL DAS REGRAS DE PING ---'
Get-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In','CoreNet-Diag-ICMP4-EchoRequest-In','Permitir-Ping-LAN' -ErrorAction SilentlyContinue |
    Select-Object Name, Enabled, Profile | Format-Table -AutoSize
