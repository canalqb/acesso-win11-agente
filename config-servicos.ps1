$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force 'C:\Temp\acesso-sys' | Out-Null
foreach ($s in @('DiagTrack','DoSvc','SysMain')) {
    try { Stop-Service -Name $s -Force -ErrorAction Stop } catch {}
    try { Set-Service -Name $s -StartupType Disabled -ErrorAction Stop } catch { "ERRO $s : $($_.Exception.Message)" }
}
Get-Service DiagTrack, DoSvc, SysMain | Select-Object Name, Status, StartType |
    Out-File 'C:\Temp\acesso-sys\servicos.txt' -Encoding utf8
