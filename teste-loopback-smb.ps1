$p = '\\127.0.0.1\ps2'
net use $p '' /user:'' 2>&1
try {
    $f = Join-Path $p 'loopback-test.txt'
    Set-Content $f 'OK' -ErrorAction Stop
    Write-Host "CRIAR: $(Get-Content $f)"
    Add-Content $f ' | editado'
    Write-Host "EDITAR: $(Get-Content $f -Raw)"
    Remove-Item $f -Force
    Write-Host 'EXCLUIR: OK'
} catch { Write-Host "ERRO: $($_.Exception.Message)" }
