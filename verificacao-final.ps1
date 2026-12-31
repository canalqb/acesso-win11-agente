$sep = '=' * 72
function Secao([string]$t) { Write-Host "`n$sep`n$t`n$sep" }

Secao 'SISTEMA E BOOT'
$os = Get-CimInstance Win32_OperatingSystem
Write-Host "OS: $($os.Caption) | build $($os.BuildNumber) | Boot: $($os.LastBootUpTime)"
Write-Host "RAM total: $([math]::Round($os.TotalVisibleMemorySize/1MB,2)) GB | livre: $([math]::Round($os.FreePhysicalMemory/1MB,2)) GB"

Secao 'DRIVERS (APOS)'
Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName -match 'Intel\(R\) HD Graphics|RTL8723B|Bluetooth 4.0' } |
    Select-Object DeviceName, DriverVersion, DriverDate | Format-Table -AutoSize
Write-Host "Dispositivos com erro: $(@(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0).Count)"

Secao 'MEMORIA VIRTUAL (APOS)'
$cs = Get-CimInstance Win32_ComputerSystem
Write-Host "AutomaticManagedPagefile: $($cs.AutomaticManagedPagefile)"
Get-CimInstance Win32_PageFileSetting | ForEach-Object { Write-Host "Setting: $($_.Name) inicial=$($_.InitialSize) max=$($_.MaximumSize)" }
Get-CimInstance Win32_PageFileUsage | ForEach-Object { Write-Host "Uso: alocado=$($_.AllocatedBaseSize) MB atual=$($_.CurrentUsage) MB pico=$($_.PeakUsage) MB" }
Write-Host "CommitLimite_GB=$([math]::Round($os.TotalVirtualMemorySize/1MB,2)) CommitAgora_GB=$([math]::Round(($os.TotalVirtualMemorySize-$os.FreeVirtualMemory)/1MB,2))"
Get-Item C:\pagefile.sys, C:\hiberfil.sys -Force -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "Arquivo $($_.Name): $([math]::Round($_.Length/1GB,2)) GB" }

Secao 'SERVICOS'
Get-Service DiagTrack, DoSvc, SysMain, Spooler, WSearch, WinDefend, sshd |
    ForEach-Object { Write-Host "$($_.Name): $($_.Status) / $($_.StartType)" }

Secao 'INICIO / CAPACIDADES / HIBERNACAO'
Write-Host "Run OneDriveSetup: $(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name OneDriveSetup -EA SilentlyContinue | Select-Object -ExpandProperty OneDriveSetup)"
Get-ScheduledTask -TaskName 'OneDrive Startup Task*' -EA SilentlyContinue | ForEach-Object { Write-Host "Tarefa $($_.TaskName): $($_.State)" }
foreach ($cap in 'Language.Handwriting~~~pt-BR~0.0.1.0','Language.OCR~~~pt-BR~0.0.1.0','Media.WindowsMediaPlayer~~~~0.0.12.0') {
    Write-Host "Capacidade $cap : $((Get-WindowsCapability -Online -Name $cap -EA SilentlyContinue).State)"
}
powercfg /a | Select-String 'Hibernar|Inicializa' | ForEach-Object { Write-Host "powercfg: $($_.Line.Trim())" }

Secao 'EFEITOS VISUAIS'
Write-Host "EnableTransparency=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency).EnableTransparency)"
Write-Host "TaskbarAnimations=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarAnimations).TaskbarAnimations)"
Write-Host "MinAnimate=$((Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name MinAnimate).MinAnimate)"

Secao 'SSH E FIREWALL'
Get-Service sshd | ForEach-Object { Write-Host "sshd: $($_.Status) / $($_.StartType)" }
Select-String -Path 'C:\ProgramData\ssh\sshd_config' -Pattern '^PubkeyAuthentication|^PasswordAuthentication|^KbdInteractiveAuthentication' | ForEach-Object { $_.Line }
Get-NetFirewallRule | Where-Object DisplayName -match 'sshd|OpenSSH' | ForEach-Object {
    $r=$_; $af=Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r
    Write-Host "Firewall $($r.DisplayName): Enabled=$($r.Enabled) Origem=$($af.RemoteAddress -join ',')"
}
Get-NetConnectionProfile | ForEach-Object { Write-Host "Rede $($_.InterfaceAlias): $($_.NetworkCategory) / $($_.IPv4Connectivity)" }
