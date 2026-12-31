function TamDir([string]$caminho) {
    if (-not (Test-Path $caminho)) { return 0 }
    try {
        $bytes = (Get-ChildItem -Path $caminho -Recurse -Force -File -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
        return [math]::Round(($bytes / 1MB), 1)
    } catch { return -1 }
}
Write-Host "TEMP usuario: $(TamDir $env:TEMP) MB"
Write-Host "Windows\Temp: $(TamDir 'C:\Windows\Temp') MB"
Write-Host "SoftwareDistribution\Download: $(TamDir 'C:\Windows\SoftwareDistribution\Download') MB"
Write-Host "Lixeira (C:\`$Recycle.Bin): $(TamDir 'C:\$Recycle.Bin') MB"
Write-Host '--- RESTAURACAO DO SISTEMA ---'
Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Select-Object -First 3 CreationTime, Description | Format-Table -AutoSize
Get-CimInstance Win32_ComputerSystem | Select-Object AutomaticManagedPagefile | Format-List
Write-Host '--- EXECUTION POLICY ---'
Get-ExecutionPolicy -List | Format-Table -AutoSize
Write-Host '--- SAUDE DO DISCO ---'
Get-PhysicalDisk | Select-Object FriendlyName, MediaType, HealthStatus | Format-Table -AutoSize
