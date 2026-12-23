$ErrorActionPreference = "Continue"
# 1. Generate Activite 2 Sysmon events (EID 1, 3, 11)
ping -n 4 192.168.56.10 | Out-Null
Invoke-WebRequest -Uri "http://192.168.56.10:8080/" -UseBasicParsing | Out-Null
"Test Sysmon CI3 Activite 2" | Out-File -FilePath "$env:USERPROFILE\Downloads\test_ci3.txt" -Encoding utf8
Start-Sleep -Seconds 2

# 2. Add curl.exe to sysmon-ci3.xml NetworkConnect & reload Sysmon (generates EID 16)
$cfgPath = "C:\TP\ressources\sysmon\sysmon-ci3.xml"
$xml = Get-Content -Path $cfgPath -Raw
if ($xml -notmatch 'curl\.exe') {
    $needle = '<Image condition="end with">\nmap.exe</Image>'
    $repl   = '<Image condition="end with">\nmap.exe</Image>' + "`r`n" + '        <Image condition="end with">\curl.exe</Image>'
    $xml = $xml.Replace($needle, $repl)
    Set-Content -Path $cfgPath -Value $xml -Encoding UTF8
}
$reloadOut = & C:\TP\Sysmon\sysmon64.exe -c $cfgPath 2>&1 | Out-String
Start-Sleep -Seconds 1

# 3. Test curl.exe (generates EID 3 for curl.exe)
& curl.exe -s http://192.168.56.10:8080/ > $null
Start-Sleep -Seconds 2

# 4. Collect all Activite 2 outputs
$out = @()
$out += "=== Sysmon -c reload ==="
$out += $reloadOut
$out += "=== Last 15 Sysmon Events ==="
$out += (Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 15 | Format-Table TimeCreated, Id, @{n='Resume';e={($_.Message -split "`n")[0]}} -AutoSize | Out-String)
$out += "=== EID 1 PING.EXE (Full Message) ==="
$pingEvt = Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=1} -MaxEvents 30 | Where-Object { $_.Message -match 'PING\.EXE' } | Select-Object -First 1
if ($pingEvt) { $out += $pingEvt.Message } else { $out += "NO PING EID 1 FOUND" }
$out += "`n=== EID 3 NetworkConnect (last 6) ==="
$out += (Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=3} -MaxEvents 6 | ForEach-Object { "--- EID 3 ---`n" + $_.Message } | Out-String)
$out += "`n=== EID 11 FileCreate (last 5) ==="
$out += (Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=11} -MaxEvents 5 | ForEach-Object { "--- EID 11 ---`n" + $_.Message } | Out-String)
$out += "`n=== EID 16 Config Change ==="
$out += (Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=16} -MaxEvents 3 | ForEach-Object { "--- EID 16 ---`n" + $_.Message } | Out-String)
$out += "`n=== J10 Event Counts (last 15 min) ==="
$out += (Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; StartTime=(Get-Date).AddMinutes(-15)} | Group-Object Id | Sort-Object Count -Descending | Select-Object Name, Count | Format-Table -AutoSize | Out-String)
$out += "`n=== Time check (before sync) ==="
$out += "Local: " + (Get-Date -Format o)
$out += "UTC  : " + ((Get-Date).ToUniversalTime().ToString("o"))
$out += (Get-TimeZone | Out-String)
$out += (w32tm /query /status 2>&1 | Out-String)

$out -join "`r`n" | Out-File -FilePath "C:\TP\out\act2_sysmon_events.txt" -Encoding utf8

# 5. Upload all C:\TP\out\*.txt to srv-log bridge
Get-ChildItem C:\TP\out\*.txt | ForEach-Object {
    $body = Get-Content $_.FullName -Raw -Encoding UTF8
    Invoke-WebRequest -Uri ("http://192.168.56.10:8888/upload?name=" + $_.Name) -Method POST -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) -UseBasicParsing | Out-Null
}
Write-Host "ACT2_ALL_DONE_AND_UPLOADED"
