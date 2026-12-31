# Inventario SOMENTE LEITURA do PC novo. Executar via SSH a partir da estacao QB.
$ErrorActionPreference = 'Continue'
$sep = '=' * 72

function Secao([string]$titulo) { Write-Host "`n$sep`n$titulo`n$sep" }

Secao 'SISTEMA'
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, `
    OSArchitecture, InstallDate, LastBootUpTime, `
    @{n='RAM_GB';e={[math]::Round($_.TotalVisibleMemorySize/1MB,2)}}, `
    @{n='RAM_Livre_GB';e={[math]::Round($_.FreePhysicalMemory/1MB,2)}} | Format-List
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, `
    @{n='RAM_Fisica_GB';e={[math]::Round($_.TotalPhysicalMemory/1GB,2)}} | Format-List
Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors | Format-Table -AutoSize

Secao 'ARMAZENAMENTO'
Get-PhysicalDisk | Select-Object FriendlyName, MediaType, `
    @{n='GB';e={[math]::Round($_.Size/1GB,1)}}, HealthStatus | Format-Table -AutoSize
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object DeviceID, `
    @{n='Total_GB';e={[math]::Round($_.Size/1GB,1)}}, `
    @{n='Livre_GB';e={[math]::Round($_.FreeSpace/1GB,1)}} | Format-Table -AutoSize

Secao 'PROGRAMAS INSTALADOS (desinstalaveis)'
Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, `
    HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*, `
    HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName } |
    Select-Object DisplayName, DisplayVersion, Publisher, InstallDate |
    Sort-Object DisplayName | Format-Table -AutoSize

Secao 'APPS DA LOJA (Appx, nao Microsoft)'
Get-AppxPackage | Where-Object { $_.Publisher -notlike 'CN=Microsoft*' -and $_.Publisher -notlike 'CN=Microsoft Corporation*' } |
    Select-Object Name, Publisher, Version | Sort-Object Name | Format-Table -AutoSize

Secao 'RECURSOS OPCIONAIS DO WINDOWS (instalados)'
Get-WindowsCapability -Online | Where-Object { $_.State -eq 'Installed' -and $_.Name -match 'OpenSSH|DirectX|Media|HelloFace|Handwriting|OCR|Mirror|Client|Server' } |
    Select-Object Name, State | Format-Table -AutoSize

Secao 'DISPOSITIVOS COM PROBLEMA OU SEM DRIVER'
Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -or $_.Status -ne 'OK' } |
    Select-Object Name, PNPClass, Status, ConfigManagerErrorCode, DeviceID | Format-Table -AutoSize

Secao 'DRIVERS DE HARDWARE PRINCIPAL'
Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPClass -in @('System','Display','Net','MEDIA','Sound','Bluetooth','Mouse','Keyboard','Biometric') -and $_.Status -eq 'OK' } |
    ForEach-Object {
        $d = Get-CimInstance Win32_SystemDriver | Where-Object { $_.Name -eq $_.Service } -ErrorAction SilentlyContinue
        [pscustomobject]@{ Classe=$_.PNPClass; Nome=$_.Name; Fabricante=$_.Manufacturer; DeviceID=$_.DeviceID }
    } | Sort-Object Classe, Nome | Format-Table -AutoSize

Secao 'MEMORIA VIRTUAL / PAGEFILE'
Get-CimInstance Win32_ComputerSystem | Select-Object AutomaticManagedPagefile | Format-List
Get-CimInstance Win32_PageFileSetting | Select-Object Name, InitialSize, MaximumSize | Format-Table -AutoSize
Get-CimInstance Win32_PageFileUsage | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage | Format-Table -AutoSize
$os = Get-CimInstance Win32_OperatingSystem
[pscustomobject]@{
    CommitLimit_GB = [math]::Round($os.TotalVirtualMemorySize/1MB,2)
    CommitAgora_GB = [math]::Round(($os.TotalVirtualMemorySize - $os.FreeVirtualMemory)/1MB,2)
    CommitLivre_GB = [math]::Round($os.FreeVirtualMemory/1MB,2)
} | Format-List

Secao 'INICIO AUTOMATICO (Run)'
Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Run, `
    HKCU:\Software\Microsoft\Windows\CurrentVersion\Run -ErrorAction SilentlyContinue |
    Select-Object PSChildName, * -Exclude PS* | Format-List

Secao 'REDE'
Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory, IPv4Connectivity | Format-Table -AutoSize
Get-NetFirewallProfile | Select-Object Name, Enabled | Format-Table -AutoSize
