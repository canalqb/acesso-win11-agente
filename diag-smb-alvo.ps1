Write-Host '--- USUARIO LOGADO NO CONSOLE ---'
(Get-CimInstance Win32_ComputerSystem).UserName
Write-Host '--- DESKTOP DO USUARIO LOGADO ---'
$d = 'C:\Users\PS2_PC\Desktop'
Write-Host "$d existe: $(Test-Path $d)"
Write-Host '--- USUARIOS LOCAIS ---'
Get-LocalUser | Select-Object Name, Enabled, PasswordRequired | Format-Table -AutoSize
Write-Host '--- COMPARTILHAMENTOS ---'
Get-SmbShare | Select-Object Name, Path | Format-Table -AutoSize
Write-Host '--- SERVIDOR SMB / FIREWALL 445 ---'
Get-Service LanmanServer, LanmanWorkstation | Select-Object Name, Status, StartType | Format-Table -AutoSize
Get-NetFirewallRule -Enabled True -Direction Inbound | ForEach-Object {
    $r=$_; $pf=Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r
    if ($pf.LocalPort -contains '445') { [pscustomobject]@{ Nome=$r.DisplayName; Origem=((Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r).RemoteAddress -join ',') } }
} | Format-Table -AutoSize
