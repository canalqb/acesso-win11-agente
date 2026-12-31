$ErrorActionPreference = 'Stop'
if (Get-Process TiWorker -ErrorAction SilentlyContinue) {
    Write-Host 'TiWorker ativo: aguardando; cache nao removida para nao interromper servico.'
    exit 0
}
$livreAntes = [math]::Round((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace/1GB, 2)
$dir = 'C:\Windows\SoftwareDistribution\Download'
$antes = [math]::Round(((Get-ChildItem $dir -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum)/1MB, 1)
Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
Get-ChildItem $dir -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Start-Service wuauserv
$depois = [math]::Round(((Get-ChildItem $dir -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum)/1MB, 1)
$livreDepois = [math]::Round((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace/1GB, 2)
Write-Host "Cache WU: $antes MB -> $depois MB"
Write-Host "Espaco livre C:: $livreAntes GB -> $livreDepois GB"
