$dir = 'C:\Windows\SoftwareDistribution\Download'
Write-Host '--- Arquivos INF no cache do Windows Update ---'
Get-ChildItem -Path $dir -Recurse -Filter '*.inf' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'netrtwlanu|igdlh|igdlh64' } |
    Select-Object FullName, Length, LastWriteTime | Format-Table -AutoSize
Write-Host '--- CABs recentes ---'
Get-ChildItem -Path $dir -Recurse -Filter '*.cab' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 10 FullName, @{n='MB';e={[math]::Round($_.Length/1MB,2)}}, LastWriteTime | Format-Table -AutoSize
