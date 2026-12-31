Get-WinEvent -FilterHashtable @{LogName='System'; Id=7002,7040} -MaxEvents 6 |
    Select-Object TimeCreated, Id, Message | Format-List
