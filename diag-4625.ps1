$e = Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 2 -ErrorAction SilentlyContinue
foreach ($x in $e) { Write-Host "=== $($x.TimeCreated) ==="; $x.Message }
