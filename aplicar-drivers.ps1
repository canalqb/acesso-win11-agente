# Instala apenas os 2 drivers assinados mais novos oferecidos pelo Windows Update.
# Ignora explicitamente o Bluetooth 1.5.1009.3 (mais antigo que o instalado 1.5.1012.3).
$ErrorActionPreference = 'Stop'
Start-Transcript -Path 'C:\Temp\acesso-drivers\instalar.log' -Force | Out-Null
$sessao = New-Object -ComObject Microsoft.Update.Session
$busca  = $sessao.CreateUpdateSearcher()
$res    = $busca.Search("IsInstalled=0 and Type='Driver'")
$permitidos = @(
    'Intel Corporation - Display - 11/10/2016 12:00:00 AM - 20.19.15.4549',
    'Realtek Semiconductor Corp. - Net - 1030.45.422.2022'
)
$selecionados = @($res.Updates | Where-Object { $permitidos -contains $_.Title })
Write-Host "Selecionados para instalacao: $($selecionados.Count)"
foreach ($u in $selecionados) { Write-Host "  + $($u.Title)" }

if ($selecionados.Count -eq 0) { throw 'Nenhum dos 2 drivers esperados foi oferecido pelo Windows Update.' }

$colecao = New-Object -ComObject Microsoft.Update.UpdateColl
foreach ($u in $selecionados) { [void]$colecao.Add($u) }

$downloader = $sessao.CreateUpdateDownloader()
$downloader.Updates = $colecao
$dl = $downloader.Download()
Write-Host "Download: $($dl.ResultCode) | $($dl.UpdateResults.Count) item(ns)"

$installer = $sessao.CreateUpdateInstaller()
$installer.Updates = $colecao
$inst = $installer.Install()
Write-Host "Instalacao: $($inst.ResultCode) | RebootRequired=$($inst.RebootRequired)"
foreach ($r in $inst.UpdateResults) { Write-Host "  -> $($r.ResultCode)" }
