Write-Host '=== HIBERNACAO ==='
powercfg /a | Select-String 'Hibernar|Inicializa' | ForEach-Object { $_.Line.Trim() }
Write-Host '=== EFEITOS VISUAIS ==='
Write-Host "EnableTransparency=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency).EnableTransparency)"
Write-Host "TaskbarAnimations=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarAnimations).TaskbarAnimations)"
Write-Host "MinAnimate=$((Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name MinAnimate).MinAnimate)"
Write-Host '=== SSH E FIREWALL ==='
Get-Service sshd | ForEach-Object { Write-Host "sshd: $($_.Status) / $($_.StartType)" }
Select-String -Path 'C:\ProgramData\ssh\sshd_config' -Pattern '^PubkeyAuthentication|^PasswordAuthentication|^KbdInteractiveAuthentication' | ForEach-Object { $_.Line }
Get-NetFirewallRule | Where-Object DisplayName -match 'sshd|OpenSSH' | ForEach-Object {
    $r=$_; $af=Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r
    Write-Host "Firewall $($r.DisplayName): Enabled=$($r.Enabled) Origem=$($af.RemoteAddress -join ',')"
}
Get-NetConnectionProfile | ForEach-Object { Write-Host "Rede $($_.InterfaceAlias): $($_.NetworkCategory) / $($_.IPv4Connectivity)" }
Write-Host '=== CAPACIDADES (DISM) ==='
dism /Online /Get-Capabilities | Select-String -Pattern 'Language.Handwriting|Language.OCR|Media.WindowsMediaPlayer|OpenSSH.Server' | ForEach-Object { $_.Line.Trim() }
