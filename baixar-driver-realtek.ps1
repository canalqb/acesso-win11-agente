$ErrorActionPreference = 'Stop'
$dir = 'C:\Temp\acesso-drivers'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$sessao = New-Object -ComObject Microsoft.Update.Session
$busca  = $sessao.CreateUpdateSearcher()
$res    = $busca.Search("IsInstalled=0 and Type='Driver'")
$u = $res.Updates | Where-Object { $_.Title -match '1030.45.422.2022' } | Select-Object -First 1
$url = $u.DownloadContents[0].DownloadUrl
$dest = Join-Path $dir 'realtek-wlan.bin'
Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
$item = Get-Item $dest
$bytes = [IO.File]::ReadAllBytes($dest)[0..3]
Write-Host "Baixado: $($item.Length) bytes | Magic: $(($bytes | ForEach-Object { $_.ToString('X2') }) -join ' ')"
Write-Host "Cabeca ASCII: $([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($dest)[0..63]))"
