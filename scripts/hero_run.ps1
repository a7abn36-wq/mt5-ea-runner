# Runs the shipped build in the visual tester and captures the chart it draws.
$ErrorActionPreference = 'Continue'
$Tag     = $env:TAG
$Symbol  = $env:SYMBOL
$Period  = $env:PERIOD
$From    = $env:FROMDATE
$To      = $env:TODATE
$Deposit = $env:DEPOSIT
$Expert  = $env:EXPERT
$Model   = if ($env:MODEL) { $env:MODEL } else { '0' }
$mt = 'C:\Program Files\MetaTrader 5'

Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
$k = 0
while ($k -lt 30 -and (Get-Process terminal64 -ErrorAction SilentlyContinue)) { Start-Sleep 2; $k += 2 }
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep 10
"terminal processes before start: " + ((Get-Process terminal64 -ErrorAction SilentlyContinue | Measure-Object).Count)
$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
if (-not $d) { throw 'no MetaQuotes terminal data directory' }
"data dir: $d"

New-Item -ItemType Directory -Force "$d\MQL5\Experts\Market" | Out-Null
Copy-Item $env:EX5 "$d\MQL5\Experts\Market\Black Wolf Gold EA.ex5" -Force
if (-not (Test-Path "$d\MQL5\Experts\Market\Black Wolf Gold EA.ex5")) { "EX5-MISSING"; exit 3 }
$Expert = 'Market\Black Wolf Gold EA'
"EX5-OK $Expert.ex5 $((Get-Item "$d\MQL5\Experts\Market\Black Wolf Gold EA.ex5").Length) bytes"

$Report = "rpt_$Tag"
$ini = @"
[Tester]
Expert=$Expert
Symbol=$Symbol
Period=$Period
Model=$Model
FromDate=$From
ToDate=$To
ForwardMode=0
Deposit=$Deposit
Currency=USD
Leverage=100
ExecutionMode=0
Optimization=0
Visual=1
Report=$Report
ReplaceReport=1
ShutdownTerminal=0
"@
($ini -split "`n" | ForEach-Object { $_.TrimEnd() }) -join "`r`n" | Set-Content "$PWD\hero_$Tag.ini" -Encoding ASCII
Get-Content "$PWD\hero_$Tag.ini"

Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\hero_$Tag.ini`""

Start-Sleep 30
python scripts/focus_max.py 2>&1 | ForEach-Object { "STARTWIN $_" }

$cap = Start-Job -ScriptBlock {
  param($wd, $tg)
  Set-Location $wd
  python scripts/hero_capture.py $tg 80 1.5 2>&1 | ForEach-Object { "CAP $_" }
} -ArgumentList "$PWD", $Tag

$found = $false; $t = 0
while ($t -lt 1200) {
  Start-Sleep 10; $t += 10
  if (Test-Path "$d\$Report.htm") { $found = $true; break }
}
"report found: $found after ${t}s"
Stop-Job $cap -ErrorAction SilentlyContinue
Remove-Job $cap -Force -ErrorAction SilentlyContinue
"captured: " + ((Get-ChildItem $PWD -Filter "hero_$Tag`_*.png" | Measure-Object).Count)
foreach ($f in (Get-ChildItem "$d" -Filter "$Report*" -ErrorAction SilentlyContinue)) {
  Copy-Item $f.FullName . -Force -ErrorAction SilentlyContinue
}
Get-ChildItem "$d\Tester\logs" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1 | ForEach-Object { Copy-Item $_.FullName ("tester_${Tag}_" + $_.Name) -Force -ErrorAction SilentlyContinue }
Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
"done"
if (-not $found) { exit 5 }
