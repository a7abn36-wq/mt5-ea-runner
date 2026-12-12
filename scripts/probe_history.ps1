$ErrorActionPreference = 'Continue'
$mt = 'C:\Program Files\MetaTrader 5'
$Symbol = if ($env:PROBE_SYMBOL) { $env:PROBE_SYMBOL } else { 'XAUUSD' }
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 5
$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
"data dir: $d"
New-Item -ItemType Directory -Force "$d\MQL5\Files" | Out-Null
Set-Content "$d\MQL5\Files\probe.cfg" "symbol=$Symbol`r`n" -Encoding ASCII
Copy-Item "$PWD\scripts\probe_history.mq5" "$d\MQL5\Scripts\" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\probe_history.mq5`"","/log:`"$PWD\compile_probe.log`"" -Wait
Get-Content "compile_probe.log" -Encoding Unicode -ErrorAction SilentlyContinue | Select-Object -Last 4 | ForEach-Object { "CP $_" }
Remove-Item "$d\MQL5\Files\history_probe.txt" -ErrorAction SilentlyContinue
"[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=probe_history`r`n" | Set-Content "$PWD\probe.ini" -Encoding ASCII
Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\probe.ini`""
$t = 0
while ($t -lt 2400) {
  Start-Sleep 10; $t += 10
  $probe = Get-Content "$d\MQL5\Files\history_probe.txt" -ErrorAction SilentlyContinue
  if ($probe -and ($probe -match '^done')) { break }
}
"probe wait ${t}s"
Get-Content "$d\MQL5\Files\history_probe.txt" -ErrorAction SilentlyContinue | ForEach-Object { "PROBE $_" }
Copy-Item "$d\MQL5\Files\history_probe.txt" . -Force -ErrorAction SilentlyContinue
Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
"done"
