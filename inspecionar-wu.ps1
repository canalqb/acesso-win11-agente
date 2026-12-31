$sessao = New-Object -ComObject Microsoft.Update.Session
$busca  = $sessao.CreateUpdateSearcher()
$res    = $busca.Search("IsInstalled=0 and Type='Driver'")
foreach ($u in $res.Updates) {
    Write-Host "=== $($u.Title)"
    Write-Host "  Identity: $($u.Identity.UpdateId) | DriverHardwareID: $($u.DriverHardwareID)"
    foreach ($c in $u.DownloadContents) {
        Write-Host "  URL: $($c.DownloadUrl) | Tam: $([math]::Round($c.DownloadSize/1MB,2)) MB"
    }
    foreach ($e in $u.WindowsDriverUpdateEntries) {
        Write-Host "  Entry: $($e.DriverHardwareID) | $($e.DriverVersion) | $($e.DriverInfName)"
    }
}
