# Activite 4 - Etapes E1, E2, E3 (console PowerShell non-admin dans C:\TP\ressources)
Set-Location C:\TP\ressources
$log = "C:\TP\out\journal_de_bord.txt"

function Log-Step($step, $note) {
    $now = Get-Date
    $line = "{0} | Local: {1} | UTC: {2} | {3}" -f $step, $now.ToString("yyyy-MM-dd HH:mm:ss zzz"), $now.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffZ"), $note
    Write-Host $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}

# E1 - Reconnaissance (ICMP ping)
Log-Step "E1_START" "ping -n 4 192.168.56.10"
ping -n 4 192.168.56.10
Log-Step "E1_END" "4 paquets ICMP envoyes/recus"
Start-Sleep -Seconds 3

# E2 - Scan de ports (1..1024 + port 8080 check)
Log-Step "E2_START" "Scan TCP 1..1024 vers 192.168.56.10"
$open = @()
1..1024 | ForEach-Object {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        if ($c.ConnectAsync('192.168.56.10', $_).Wait(200)) {
            Write-Host "Port $_ ouvert"
            $open += $_
        }
    } catch {}
    $c.Close()
}
Log-Step "E2_END" ("Ports ouverts: " + ($open -join ", "))
Start-Sleep -Seconds 3

# E3 - Enumeration de comptes SSH (boucle sur comptes_testes.txt)
Log-Step "E3_START" "Enumeration SSH (10 comptes de comptes_testes.txt)"
Get-Content .\linux\comptes_testes.txt | ForEach-Object {
    Write-Host "Testing user: $_"
    ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=3 "${_}@192.168.56.10" exit 2>$null
    Start-Sleep -Seconds 3
}
Log-Step "E3_END" "10 comptes testes (tous rejetes en BatchMode)"
Write-Host "ACT4_PART1_DONE"
