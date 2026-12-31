$c = Get-SmbServerConfiguration
$r = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
Write-Host "RequireSecuritySignature=$($c.RequireSecuritySignature) | RestrictNullSessAccess=$($r.restrictnullsessaccess) | NullSessionShares=$($r.NullSessionShares -join ',')"
Write-Host "LanmanServer: $((Get-Service LanmanServer).Status)"
