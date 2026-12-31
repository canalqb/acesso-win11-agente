$ErrorActionPreference = 'Stop'
$url = 'https://dl.google.com/chrome/install/latest/chrome_installer.exe'
$dest = Join-Path $env:TEMP 'chrome_installer.exe'
Write-Host 'Baixando Chrome Enterprise Installer (oficial Google)...'
Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -MaximumRedirection 5
Write-Host "Download: $([math]::Round((Get-Item $dest).Length/1MB,1)) MB"
$p = Start-Process -FilePath $dest -ArgumentList '/silent','/install' -Wait -PassThru
Write-Host "Instalador exit code: $($p.ExitCode)"
Remove-Item $dest -Force -ErrorAction SilentlyContinue
$exe = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
if (Test-Path $exe) {
    $v = (Get-Item $exe).VersionInfo.ProductVersion
    Write-Host "Chrome instalado: $exe | versao $v"
} else { Write-Host 'Chrome NAO encontrado no caminho padrao' }
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Google Chrome' -ErrorAction SilentlyContinue |
    Select-Object DisplayName, DisplayVersion, Publisher | Format-List
