$sep = '=' * 72
function Secao([string]$t) { Write-Host "`n$sep`n$t`n$sep" }
function TamMB([string]$p) {
    if (-not (Test-Path $p)) { return 0 }
    try { return [math]::Round(((Get-ChildItem $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum)/1MB, 1) }
    catch { return -1 }
}

Secao 'MEMORIA E PROCESSOS (TOP 15 RAM)'
$os = Get-CimInstance Win32_OperatingSystem
Write-Host "RAM livre: $([math]::Round($os.FreePhysicalMemory/1MB,2)) GB de $([math]::Round($os.TotalVisibleMemorySize/1MB,2)) GB"
Write-Host "Commit: $([math]::Round(($os.TotalVirtualMemorySize-$os.FreeVirtualMemory)/1MB,2)) / $([math]::Round($os.TotalVirtualMemorySize/1MB,2)) GB"
Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 |
    ForEach-Object { "{0,-32} {1,8:N1} MB  CPU={2,7:N1}s" -f $_.ProcessName, ($_.WorkingSet64/1MB), $_.CPU }

Secao 'COMPRESSAO DE MEMORIA E TRIM'
Get-MMAgent | Select-Object MemoryCompression, ApplicationLaunchPrefetching, PageCombining | Format-List
fsutil behavior query DisableDeleteNotify

Secao 'PLANO DE ENERGIA E COMPACTOS'
powercfg /getactivescheme
compact.exe /compactos:query

Secao 'DIRETORIOS CANDIDATOS A LIMPEZA (MB)'
foreach ($d in @('C:\Windows\Prefetch','C:\Windows\SoftwareDistribution\DeliveryOptimization','C:\Windows\Installer','C:\Windows\WinSxS','C:\ProgramData','C:\Users\winadmin\AppData\Local\Temp')) {
    Write-Host "$d : $(TamMB $d) MB"
}
vssadmin list shadowstorage 2>&1 | Select-String 'Volume|Usado|Usada|Max|Maximum' | ForEach-Object { $_.Line.Trim() }

Secao 'INICIO AUTOMATICO (Run e pasta Startup)'
Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run','HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue |
    Select-Object PSChildName, * -Exclude PS* | Format-List
Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup",'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Startup' -ErrorAction SilentlyContinue | Select-Object Name

Secao 'INTERFACE / CONTEUDO / WIDGETS (valores atuais)'
foreach ($kv in @(
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','TaskbarDa'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','TaskbarMn'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','Start_TrackProgs'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager','SubscribedContent-338389Enabled'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager','SilentInstalledAppsEnabled'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager','RotatingLockScreenOverlayEnabled'),
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds','EnableFeeds'),
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization','DODownloadMode')
)) {
    $v = (Get-ItemProperty -Path $kv[0] -Name $kv[1] -ErrorAction SilentlyContinue).$($kv[1])
    Write-Host "$($kv[0].Split('\')[-1])\$($kv[1]) = $v"
}

Secao 'ANALISE DO COMPONENT STORE (DISM, somente leitura)'
dism /Online /Cleanup-Image /AnalyzeComponentStore | Select-String 'Tamanho|Reclaimable|Recuper|Component|component|Limpeza|Cleanup|Data|Date' | ForEach-Object { $_.Line.Trim() }
