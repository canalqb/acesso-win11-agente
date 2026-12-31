$os = Get-CimInstance Win32_OperatingSystem
Write-Host "Agora: $(Get-Date -Format o)"
Write-Host "LastBootUpTime (CIM): $($os.LastBootUpTime)"
Write-Host "Uptime (TickCount): $([math]::Round([Environment]::TickCount/1000/60,1)) min"
$cs = Get-CimInstance Win32_ComputerSystem
Write-Host "AutomaticManagedPagefile: $($cs.AutomaticManagedPagefile)"
foreach ($p in (Get-CimInstance Win32_PageFileSetting)) { Write-Host "Setting: $($p.Name) inicial=$($p.InitialSize) max=$($p.MaximumSize)" }
foreach ($u in (Get-CimInstance Win32_PageFileUsage)) { Write-Host "Uso: $($u.Name) alocado=$($u.AllocatedBaseSize) atual=$($u.CurrentUsage) pico=$($u.PeakUsage)" }
Write-Host "CommitLimite_GB=$([math]::Round($os.TotalVirtualMemorySize/1MB,2)) CommitAgora_GB=$([math]::Round(($os.TotalVirtualMemorySize-$os.FreeVirtualMemory)/1MB,2))"
Get-Service DiagTrack, DoSvc, SysMain | ForEach-Object { Write-Host "Servico $($_.Name): $($_.Status) / $($_.StartType)" }
Get-WinEvent -LogName System -MaxEvents 5 | ForEach-Object { Write-Host "Evento $($_.TimeCreated) id=$($_.Id) $($_.ProviderName)" }
