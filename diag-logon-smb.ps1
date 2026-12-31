Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625,4624} -MaxEvents 12 -ErrorAction SilentlyContinue |
    ForEach-Object {
        $m = $_.Message
        [pscustomobject]@{
            Hora = $_.TimeCreated
            Id = $_.Id
            Conta = [regex]::Match($m,'Nome da Conta:\s*(\S+)').Groups[1].Value
            Status = [regex]::Match($m,'Status da Falha:\s*(\S+)').Groups[1].Value
            SubStatus = [regex]::Match($m,'Substatus da Falha:\s*(\S+)').Groups[1].Value
            IP = [regex]::Match($m,'Endereço de Rede:\s*(\S+)').Groups[1].Value
            LogonTipo = [regex]::Match($m,'Tipo de Logon:\s*(\d+)').Groups[1].Value
        }
    } | Format-Table -AutoSize
