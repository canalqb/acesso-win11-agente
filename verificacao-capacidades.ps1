foreach ($cap in @('Language.Handwriting~~~pt-BR~0.0.1.0','Language.OCR~~~pt-BR~0.0.1.0','Media.WindowsMediaPlayer~~~~0.0.12.0','OpenSSH.Server~~~~0.0.1.0')) {
    $linha = dism /Online /Get-CapabilityInfo /CapabilityName:$cap | Select-String 'Estado|State'
    Write-Host "$cap -> $($linha -join ' ')"
}
Write-Host '=== POWERCFG /A (COMPLETO) ==='
powercfg /a
