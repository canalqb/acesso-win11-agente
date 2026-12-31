$ErrorActionPreference = 'Stop'
$pasta = 'C:\Users\PS2_PC\Desktop\ps2'
Write-Host '[1] Contas locais sem senha'
foreach ($u in @('ps2','Qb')) {
    if (-not (Get-LocalUser -Name $u -ErrorAction SilentlyContinue)) {
        New-LocalUser -Name $u -NoPassword -Description 'Acesso SMB sem senha' | Out-Null
        Write-Host "  criada: $u"
    }
}
Write-Host '[2] Compartilhamento SMB'
if (Get-SmbShare -Name 'ps2' -ErrorAction SilentlyContinue) { Remove-SmbShare -Name 'ps2' -Force }
New-SmbShare -Name 'ps2' -Path $pasta -FullAccess @('Todos','ps2','Qb') | Out-Null
Write-Host '[3] Evidencias'
Get-SmbShare -Name 'ps2' | Select-Object Name, Path | Format-List
Get-SmbShareAccess -Name 'ps2' | Format-Table -AutoSize
Get-LocalUser -Name ps2, Qb | Select-Object Name, Enabled, PasswordRequired | Format-Table -AutoSize
