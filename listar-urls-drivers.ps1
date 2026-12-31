$sessao = New-Object -ComObject Microsoft.Update.Session
$busca  = $sessao.CreateUpdateSearcher()
$res    = $busca.Search("IsInstalled=0 and Type='Driver'")
foreach ($u in $res.Updates) {
    Write-Host "=== $($u.Title)"
    Write-Host "UpdateID: $($u.UpdateIdentity.UpdateId)"
    foreach ($b in $u.BundledUpdates) {
        foreach ($c in $b.DownloadContents) {
            Write-Host "  URL: $($c.DownloadUrl)"
            Write-Host "  Tam: $([math]::Round($c.DownloadSize/1MB,2)) MB"
        }
    }
}
