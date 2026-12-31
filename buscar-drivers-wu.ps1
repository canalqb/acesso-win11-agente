# Consulta SOMENTE LEITURA de drivers disponiveis no Windows Update (nao instala nada)
try {
    $sessao = New-Object -ComObject Microsoft.Update.Session
    $busca = $sessao.CreateUpdateSearcher()
    $res = $busca.Search("IsInstalled=0 and Type='Driver'")
    Write-Host "Drivers oferecidos pelo Windows Update: $($res.Updates.Count)"
    $itens = foreach ($u in $res.Updates) {
        [pscustomobject]@{
            Titulo = $u.Title
            Fabricante = $u.DriverManufacturer
            Modelo = $u.DriverModel
            Versao = $u.DriverVersion
            Data = $u.DriverDate
            Baixado = $u.IsDownloaded
        }
    }
    $itens | Format-List
} catch {
    Write-Host "Falha na consulta: $($_.Exception.Message)"
}
