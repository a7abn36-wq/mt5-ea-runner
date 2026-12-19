$ErrorActionPreference = 'Continue'
$Tag     = $env:TAG
$Visual  = if ($env:VISUAL) { $env:VISUAL } else { '0' }
$Symbol  = $env:SYMBOL
$Period  = $env:PERIOD
$From    = $env:FROMDATE
$To      = $env:TODATE
$Deposit = $env:DEPOSIT
$Lot     = $env:LOT
$Model   = [int]$env:MODEL
$Expert  = $env:EXPERT
$MaxWait = [int]$env:MAXWAIT
$SL      = if ($env:STOPLOSS)   { $env:STOPLOSS }   else { '250' }
$TP      = if ($env:TAKEPROFIT) { $env:TAKEPROFIT } else { '500' }
$Trail   = if ($env:TRAILING)   { $env:TRAILING }   else { '50' }
$UseATR  = if ($env:USEATR)    { $env:USEATR }    else { '0' }
$AtrP    = if ($env:ATRPERIOD) { $env:ATRPERIOD } else { '14' }
$AtrM    = if ($env:ATRMULT)   { $env:ATRMULT }   else { '1.0' }
$StopMode = if ($env:STOPMODE) { $env:STOPMODE } else { '0' }
$RR      = if ($env:RISKREWARD) { $env:RISKREWARD } else { '2.0' }
$Filt    = if ($env:FILTERMODE) { $env:FILTERMODE } else { '0' }
$mt = 'C:\Program Files\MetaTrader 5'

Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
$kw = 0
while ($kw -lt 60 -and (Get-Process terminal64 -ErrorAction SilentlyContinue)) { Start-Sleep 2; $kw += 2 }
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep 10
"waited ${kw}s for the previous terminal to exit; processes now: " + ((Get-Process terminal64 -ErrorAction SilentlyContinue | Measure-Object).Count)
$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
if (-not $d) { throw 'no MetaQuotes terminal data directory' }
"data dir: $d"

# ---------- 1) a logged-in account must exist before the tester will run ----------
Copy-Item "$PWD\scripts\whoami.mq5" "$d\MQL5\Scripts\" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\whoami.mq5`"","/log:`"$PWD\compile_whoami.log`"" -Wait
Remove-Item "$d\MQL5\Files\who.txt" -ErrorAction SilentlyContinue
"[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=whoami`r`n" | Set-Content "$PWD\who.ini" -Encoding ASCII
Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\who.ini`""
$t = 0
while ($t -lt 240 -and -not (Test-Path "$d\MQL5\Files\who.txt")) { Start-Sleep 5; $t += 5 }
"account check wait ${t}s"
$who = Get-Content "$d\MQL5\Files\who.txt" -ErrorAction SilentlyContinue
if (-not $who) {
  "NO-ACCOUNT - the terminal has no logged-in account, the tester cannot run"
  Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
  exit 4
}
$who | ForEach-Object { "WHO $_" }
Copy-Item "$d\MQL5\Files\who.txt" . -Force
Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 8
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 5

# ---------- 1b) compile the indicator the expert calls ----------
if ($env:INDICATOR_SOURCE) {
  New-Item -ItemType Directory -Force "$d\MQL5\Indicators" | Out-Null
  $isrc = $env:INDICATOR_SOURCE.TrimStart([char]0xFEFF)
  $enc = New-Object System.Text.UTF8Encoding($true)
  [System.IO.File]::WriteAllText("$d\MQL5\Indicators\WolfSuperTrendFusion.mq5", $isrc, $enc)
  Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Indicators\WolfSuperTrendFusion.mq5`"","/log:`"$PWD\compile_ind_$Tag.log`"" -Wait
  Get-Content "compile_ind_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue | Select-Object -Last 3 | ForEach-Object { "CIND $_" }
  if (-not (Test-Path "$d\MQL5\Indicators\WolfSuperTrendFusion.ex5")) { "INDICATOR-COMPILE-FAILED"; exit 9 }
  "INDICATOR-OK WolfSuperTrendFusion.ex5"
}

# ---------- 2) install the expert ----------
# EX5 = a precompiled expert to run as-is (the Market demo build). When it is
# set nothing is compiled and no source is involved: the binary that ships to
# buyers is what the tester runs.
if ($env:EX5) {
  New-Item -ItemType Directory -Force "$d\MQL5\Experts" | Out-Null
  Copy-Item $env:EX5 "$d\MQL5\Experts\$Expert.ex5" -Force
  if (-not (Test-Path "$d\MQL5\Experts\$Expert.ex5")) { "EX5-MISSING - $env:EX5"; exit 3 }
  "EX5-OK $Expert.ex5 $((Get-Item "$d\MQL5\Experts\$Expert.ex5").Length) bytes from $env:EX5"
} else {
Copy-Item "$PWD\ea.mq5" "$d\MQL5\Experts\$Expert.mq5" -Force
if (Test-Path "$PWD\Dashboard.mqh") {
  Copy-Item "$PWD\Dashboard.mqh" "$d\MQL5\Experts\Dashboard.mqh" -Force
  "Dashboard.mqh copied next to the expert"
}
if (Test-Path "$PWD\badge.bmp") {
  New-Item -ItemType Directory -Force "$d\MQL5\Images\BlackWolf" | Out-Null
  Copy-Item "$PWD\badge.bmp" "$d\MQL5\Images\BlackWolf\badge.bmp" -Force
  "badge.bmp copied to MQL5\Images\BlackWolf"
}
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Experts\$Expert.mq5`"","/log:`"$PWD\compile_$Tag.log`"" -Wait
$clog = Get-Content "compile_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue
$clog | Select-Object -Last 10 | ForEach-Object { "CL $_" }
if (-not (Test-Path "$d\MQL5\Experts\$Expert.ex5")) {
  "COMPILE-FAILED - no ex5 produced"
  exit 3
}
"COMPILE-OK $Expert.ex5"
}

# ---------- 2b) optional: fixed-spread custom symbol ----------
if ($env:FIXSPREAD -and $env:FIXSPREAD -ne '0') {
  $target = if ($env:FIXNAME) { $env:FIXNAME } else { "${Symbol}_FIX" }
  $cfg = "source=$Symbol`r`ntarget=$target`r`nspread_price=$env:FIXSPREAD`r`nmeasure=1`r`nfrom=$From`r`nto=$To`r`n"
  New-Item -ItemType Directory -Force "$d\MQL5\Files" | Out-Null
  Set-Content "$d\MQL5\Files\fixspread.cfg" $cfg -Encoding ASCII
  Remove-Item "$d\MQL5\Files\fixspread_status.txt" -ErrorAction SilentlyContinue
  Copy-Item "$PWD\scripts\make_fixed_spread_symbol.mq5" "$d\MQL5\Scripts\" -Force
  Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\make_fixed_spread_symbol.mq5`"","/log:`"$PWD\compile_fixspread.log`"" -Wait
  Get-Content "compile_fixspread.log" -Encoding Unicode -ErrorAction SilentlyContinue | Select-Object -Last 4 | ForEach-Object { "CF $_" }
  "[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=make_fixed_spread_symbol`r`n" | Set-Content "$PWD\fixspread.ini" -Encoding ASCII
  Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\fixspread.ini`""
  $t = 0
  while ($t -lt 900) {
    Start-Sleep 5; $t += 5
    $probe = Get-Content "$d\MQL5\Files\fixspread_status.txt" -ErrorAction SilentlyContinue
    if ($probe -and ($probe -match 'done' -or $probe -match 'aborting')) { break }
  }
  "fixspread wait ${t}s"
  Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
  Start-Sleep 8
  Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 5
  Get-Content "$d\MQL5\Files\fixspread_status.txt" -ErrorAction SilentlyContinue | ForEach-Object { "FIX $_" }
  Copy-Item "$d\MQL5\Files\fixspread_status.txt" . -Force -ErrorAction SilentlyContinue
  Copy-Item "$d\MQL5\Files\fixspread.cfg" . -Force -ErrorAction SilentlyContinue
  if (-not (Test-Path "$d\MQL5\Files\fixspread_status.txt")) { "FIXSPREAD-FAILED - no status file"; exit 6 }
  # hard check: the custom symbol must carry the whole requested window,
  # otherwise a partial history would be reported as a full-year result
  $st = Get-Content "$d\MQL5\Files\fixspread_status.txt" -ErrorAction SilentlyContinue
  $copied = 0; $slices = 0
  foreach ($line in $st) {
    if ($line -match 'rates copied:\s*(\d+)\s*over\s*(\d+)\s*monthly') { $copied = [int]$matches[1]; $slices = [int]$matches[2] }
  }
  $rangeLine = ($st | Where-Object { $_ -match 'imported range:' } | Select-Object -First 1)
  "IMPORT-CHECK copied=$copied slices=$slices range=$rangeLine"
  # derive the expectation from the window actually requested, so a shorter
  # window is not judged against a full-year bar count
  $fdt = [datetime]::ParseExact($From, 'yyyy.MM.dd', $null)
  $tdt = [datetime]::ParseExact($To, 'yyyy.MM.dd', $null)
  $winDays = ($tdt - $fdt).TotalDays
  $expectSlices = [int](($tdt.Year - $fdt.Year) * 12 + ($tdt.Month - $fdt.Month)) + 1
  $minBars = [int]($winDays * 1440 * 0.4)
  if ($slices -lt ($expectSlices - 1) -or $copied -lt $minBars) {
    "IMPORT-SHORT - custom symbol did not receive the full window ($copied M1 bars over $slices slices, needed at least $minBars); refusing to run the tester"
    exit 7
  }
  if ($rangeLine -match 'range:\s*(\d{4}\.\d{2}\.\d{2})[^.]*\.\.\s*(\d{4}\.\d{2}\.\d{2})') {
    $firstBar = $matches[1]; $lastBar = $matches[2]
    $wantFirst = $From; $wantLast = $To
    $d1 = ([datetime]::ParseExact($firstBar, 'yyyy.MM.dd', $null) - [datetime]::ParseExact($wantFirst, 'yyyy.MM.dd', $null)).TotalDays
    $d2 = ([datetime]::ParseExact($wantLast, 'yyyy.MM.dd', $null) - [datetime]::ParseExact($lastBar, 'yyyy.MM.dd', $null)).TotalDays
    "IMPORT-RANGE first=$firstBar (offset $d1 d) last=$lastBar (short by $d2 d)"
    if ($d1 -gt 7 -or $d2 -gt 7) {
      "IMPORT-SHORT - custom symbol range does not cover the requested window; refusing to run the tester"
      exit 7
    }
  }
  $Symbol = $target
  "tester will run on custom symbol $Symbol with fixed spread $($env:FIXSPREAD)"
}

# ---------- 2c) optional: build the symbol from HistData M1 csv files ----------
if ($env:HISTCSV -eq '1') {
  $target = if ($env:HISTTARGET) { $env:HISTTARGET } else { 'XAUUSD_HD' }
  New-Item -ItemType Directory -Force "$d\MQL5\Files\hd" | Out-Null
  Copy-Item "$PWD\hd\*.csv" "$d\MQL5\Files\hd\" -Force
  "csv copied: " + ((Get-ChildItem "$d\MQL5\Files\hd" -Filter *.csv | Measure-Object).Count)
  Set-Content "$d\MQL5\Files\histimport.cfg" "target=$target`r`nspread_points=$($env:HISTSPREAD)`r`ndir=hd`r`n" -Encoding ASCII
  Remove-Item "$d\MQL5\Files\histimport_status.txt" -ErrorAction SilentlyContinue
  Copy-Item "$PWD\scripts\import_csv_history.mq5" "$d\MQL5\Scripts\" -Force
  Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\import_csv_history.mq5`"","/log:`"$PWD\compile_histimport.log`"" -Wait
  Get-Content "compile_histimport.log" -Encoding Unicode -ErrorAction SilentlyContinue | Select-Object -Last 4 | ForEach-Object { "CH $_" }
  "[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=import_csv_history`r`n" | Set-Content "$PWD\histimport.ini" -Encoding ASCII
  Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\histimport.ini`""
  $t = 0
  while ($t -lt 3600) {
    Start-Sleep 10; $t += 10
    $probe = Get-Content "$d\MQL5\Files\histimport_status.txt" -ErrorAction SilentlyContinue
    if ($probe -and ($probe -match 'done')) { break }
  }
  "histimport wait ${t}s"
  Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
  Start-Sleep 8
  Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 5
  Get-Content "$d\MQL5\Files\histimport_status.txt" -ErrorAction SilentlyContinue | ForEach-Object { "HIST $_" }
  Copy-Item "$d\MQL5\Files\histimport_status.txt" . -Force -ErrorAction SilentlyContinue
  Copy-Item "$d\MQL5\Files\histimport.cfg" . -Force -ErrorAction SilentlyContinue
  $st = Get-Content "$d\MQL5\Files\histimport_status.txt" -ErrorAction SilentlyContinue
  $total = 0
  foreach ($line in $st) { if ($line -match 'total bars=(\d+)') { $total = [int64]$matches[1] } }
  $rangeLine = ($st | Where-Object { $_ -match 'imported range:' } | Select-Object -First 1)
  "IMPORT-CHECK total=$total range=$rangeLine"
  if ($total -lt 3000000) { "HISTIMPORT-SHORT - only $total M1 bars; refusing to run the tester"; exit 8 }
  if ($rangeLine -match 'range:\s*(\d{4}\.\d{2}\.\d{2})[^.]*\.\.\s*(\d{4}\.\d{2}\.\d{2})') {
    $firstBar = $matches[1]; $lastBar = $matches[2]
    $d1 = ([datetime]::ParseExact($firstBar, 'yyyy.MM.dd', $null) - [datetime]::ParseExact($From, 'yyyy.MM.dd', $null)).TotalDays
    $d2 = ([datetime]::ParseExact($To, 'yyyy.MM.dd', $null) - [datetime]::ParseExact($lastBar, 'yyyy.MM.dd', $null)).TotalDays
    "IMPORT-RANGE first=$firstBar (offset $d1 d) last=$lastBar (short by $d2 d)"
    if ($d1 -gt 45 -or $d2 -gt 45) { "HISTIMPORT-SHORT - range does not cover the requested window"; exit 8 }
  }
  $Symbol = $target
  "tester will run on $Symbol built from HistData with a fixed $($env:HISTSPREAD)-point spread"
}

# ---------- 3) strategy tester ----------
$Report = "rpt_$Tag"
Remove-Item "$d\$Report*" -ErrorAction SilentlyContinue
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
Visual=$Visual
Report=$Report
ReplaceReport=1
ShutdownTerminal=0
[TesterInputs]
LotSize=$Lot
StopLoss=$SL
TakeProfit=$TP
TrailingStop=$Trail
UseATRTrail=$UseATR
ATRPeriod=$AtrP
ATRMult=$AtrM
StopMode=$StopMode
RiskReward=$RR
FilterMode=$Filt
InpTakeAPlus=$env:TAKEAPLUS
InpTakeB=$env:TAKEB
InpRefMode=$env:REFMODE
"@
if ($env:EXTRAINPUTS) {
  $pairs = $env:EXTRAINPUTS -split ';' | Where-Object { $_.Trim() -ne '' }
  if ($pairs) { $ini = $ini.TrimEnd() + "`r`n" + (($pairs -join "`r`n")) }
  "EXTRA tester inputs:"; $pairs
}
($ini -split "`n" | ForEach-Object { $_.TrimEnd() }) -join "`r`n" | Set-Content "$PWD\tester_$Tag.ini" -Encoding ASCII
"--- tester_$Tag.ini ---"
Get-Content "$PWD\tester_$Tag.ini"

$watch = Start-Job -ScriptBlock {
  param($p1, $p2)
  while ($true) {
    Start-Sleep 45
    foreach ($p in @($p1, $p2)) {
      if ($p -and (Test-Path $p)) {
        Get-ChildItem $p -Recurse -Filter *.log -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 80MB } | ForEach-Object { try { Clear-Content $_.FullName -Force -ErrorAction Stop } catch {} }
      }
    }
  }
} -ArgumentList "$d\Tester", "$env:APPDATA\MetaQuotes\Tester"
# ---------- 1c) save a real chart template with the tester arrows off ----------
if ($env:TPLTRADES -eq '1' -or $env:TPLTRADES -eq '0') {
  Copy-Item "$PWD\scripts\mktpl.mq5" "$d\MQL5\Scripts\" -Force
  Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\mktpl.mq5`"","/log:`"$PWD\compile_mktpl.log`"" -Wait
  Remove-Item "$d\MQL5\Files\mktpl.txt" -ErrorAction SilentlyContinue
  "[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=mktpl`r`n" | Set-Content "$PWD\mktpl.ini" -Encoding ASCII
  Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\mktpl.ini`""
  $t2 = 0
  while ($t2 -lt 150 -and -not (Test-Path "$d\MQL5\Files\mktpl.txt")) { Start-Sleep 5; $t2 += 5 }
  "TPL save wait ${t2}s"
  Get-Content "$d\MQL5\Files\mktpl.txt" -ErrorAction SilentlyContinue | ForEach-Object { "TPL| $_" }
  Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 8
  $tp = "$d\MQL5\Profiles\Templates\$Expert.tpl"
  if (Test-Path $tp) {
    "TPL real template written $tp " + (Get-Item $tp).Length + " bytes"
    (Select-String -Path $tp -Pattern 'trades=' -SimpleMatch | ForEach-Object { "TPL| " + $_.Line })
  } else { "TPL real template MISSING, will fall back" }
}

# ---------- 1d) a clean chart template for the visual frame ----------
# MT5 applies the template named after the expert to the visual tester chart and,
# when that template exists, draws none of the expert's own indicators. That is
# how the direction indicator is kept off the picture.
if (($env:TPLTRADES -eq '1' -or $env:TPLTRADES -eq '0') -and -not (Test-Path "$d\MQL5\Profiles\Templates\$Expert.tpl")) {
  $tpldir = "$d\MQL5\Profiles\Templates"
  New-Item -ItemType Directory -Force $tpldir | Out-Null
  $src = Join-Path $tpldir 'default.tpl'
  if (-not (Test-Path $src)) { $src = Join-Path $tpldir 'tester.tpl' }
  if (Test-Path $src) {
    $txt = Get-Content $src -Raw
    "TPL source $src length $($txt.Length)"
  } else {
    "NO TPL SOURCE FOUND, writing a minimal one"
    Get-ChildItem $tpldir -ErrorAction SilentlyContinue | ForEach-Object { "TPL present: " + $_.Name }
    $txt = "<chart>`r`nid=132000000000000000`r`nsymbol=XAUUSD`r`nperiod_type=0`r`nperiod_size=5`r`ndigits=2`r`ntrades=true`r`nshow_grid=true`r`nshow_period_separators=true`r`nshow_volumes=true`r`nshow_ask_line=true`r`nshow_bid_line=true`r`nshow_ohlc=false`r`n<window>`r`nheight=100`r`nwidth=100`r`ntop=0`r`nleft=0`r`ntype=0`r`nfloating=false`r`n</window>`r`n</chart>`r`n"
  }
  $before = ([regex]::Matches($txt, '(?s)<indicator>')).Count
  $txt = [regex]::Replace($txt, '(?s)<indicator>.*?</indicator>', '')
  "TPL indicator blocks removed: $before"
  if ($env:TPLTRADES -eq '0') { $txt = [regex]::Replace($txt, 'trades=\w+', 'trades=false') }
  $out = Join-Path $tpldir "$Expert.tpl"
  [System.IO.File]::WriteAllText($out, $txt, (New-Object System.Text.ASCIIEncoding))
  "TPL written $out " + (Get-Item $out).Length + " bytes, TPLTRADES=$env:TPLTRADES"
  (Get-Content $out -TotalCount 24) | ForEach-Object { "TPL| $_" }
  (Select-String -Path $out -Pattern 'trades=' -SimpleMatch | ForEach-Object { "TPL| " + $_.Line })
}

Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\tester_$Tag.ini`""
if ($Visual -eq '1') {
  Start-Sleep 40
  python scripts/focus_max.py 2>&1 | ForEach-Object { "FOCUS $_" }
  Start-Sleep 5
}

# capture the screen while the tester is still executing, so the run leaves
# evidence of the tester mid-run and not only of its finished window
$liveShot = Start-Job -ScriptBlock {
  param($wd, $tg)
  Set-Location $wd
  for ($i = 1; $i -le 60; $i++) {
    Start-Sleep 6
    python scripts/live_shot.py $tg $i 2>&1 | ForEach-Object { "LIVE $_" }
  }
} -ArgumentList "$PWD", "$Tag"

# wait for the report html itself: the tester writes the report images before the
# html, so matching rpt_* matches too early and the terminal gets killed mid-write
$found = $false; $t = 0
while ($t -lt $MaxWait) {
  Start-Sleep 10; $t += 10
  if (Test-Path "$d\$Report.htm") { $found = $true; break }
}
"report htm found: $found after ${t}s"
$prev = -1; $stable = 0
for ($k = 0; $k -lt 240; $k++) {
  Start-Sleep 5
  $sz = (Get-Item "$d\$Report.htm" -ErrorAction SilentlyContinue).Length
  if ($sz -and $sz -gt 0 -and $sz -eq $prev) { $stable++; if ($stable -ge 3) { break } } else { $stable = 0 }
  $prev = $sz
}
"report size stable at $prev bytes"

Stop-Job $liveShot -ErrorAction SilentlyContinue
Remove-Job $liveShot -Force -ErrorAction SilentlyContinue
"live shots captured: " + ((Get-ChildItem $PWD -Filter "live_$Tag`_*.png" | Measure-Object).Count)
python scripts\shot_tester.py $Tag 2>&1 | ForEach-Object { "SHOT $_" }

foreach ($f in (Get-ChildItem "$d" -Filter "$Report*" -ErrorAction SilentlyContinue)) {
  for ($a = 1; $a -le 8; $a++) {
    Copy-Item $f.FullName . -Force -ErrorAction SilentlyContinue
    if (Test-Path (Join-Path $PWD $f.Name)) { break }
    Start-Sleep 10
  }
}
"copied report files: " + ((Get-ChildItem $PWD -Filter "$Report*" | Measure-Object).Count)
Get-ChildItem "$d\Tester\logs" -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Length -lt 200MB) { Copy-Item $_.FullName ("tester_${Tag}_" + $_.Name) -Force -ErrorAction SilentlyContinue } }
"--- tester log tail ---"
Get-ChildItem "$d\Tester\logs" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1 | ForEach-Object { Get-Content $_.FullName -Tail 40 -ErrorAction SilentlyContinue }
Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Stop-Job $watch -ErrorAction SilentlyContinue; Remove-Job $watch -Force -ErrorAction SilentlyContinue
Remove-Item "$d\MQL5\Experts\$Expert.mq5" -Force -ErrorAction SilentlyContinue
Remove-Item "$d\MQL5\Experts\$Expert.ex5" -Force -ErrorAction SilentlyContinue
# ---------- 4) optional: measure the feed's own spread in the tester ----------
if ($env:SPREADSTATS -eq '1') {
  $ssSymbol = if ($env:SPREADSYMBOL) { $env:SPREADSYMBOL } else { 'XAUUSD' }
  $common = "$env:APPDATA\MetaQuotes\Terminal\Common\Files"
  New-Item -ItemType Directory -Force $common | Out-Null
  Remove-Item "$common\spreadstats.txt" -ErrorAction SilentlyContinue
  Copy-Item "$PWD\scripts\SpreadStats.mq5" "$d\MQL5\Experts\SpreadStats.mq5" -Force
  Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Experts\SpreadStats.mq5`"","/log:`"$PWD\compile_spreadstats.log`"" -Wait
  Get-Content "compile_spreadstats.log" -Encoding Unicode -ErrorAction SilentlyContinue | Select-Object -Last 3 | ForEach-Object { "CS $_" }
  $ini2 = @"
[Tester]
Expert=SpreadStats
Symbol=$ssSymbol
Period=M1
Model=$Model
FromDate=$From
ToDate=$To
ForwardMode=0
Deposit=10000
Currency=USD
Leverage=100
Optimization=0
Visual=$Visual
Report=rptstats_$Tag
ReplaceReport=1
ShutdownTerminal=0
"@
  ($ini2 -split "`n" | ForEach-Object { $_.TrimEnd() }) -join "`r`n" | Set-Content "$PWD\tester_stats_$Tag.ini" -Encoding ASCII
  Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\tester_stats_$Tag.ini`""
  $t2 = 0
  while ($t2 -lt 1500 -and -not (Test-Path "$d\rptstats_$Tag.htm")) { Start-Sleep 10; $t2 += 10 }
  "spreadstats tester wait ${t2}s"
  Start-Sleep 10
  Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
  Start-Sleep 8
  Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 5
  Copy-Item "$common\spreadstats.txt" . -Force -ErrorAction SilentlyContinue
  Get-Content "spreadstats.txt" -ErrorAction SilentlyContinue | ForEach-Object { "SPREADSTAT $_" }
  Copy-Item "$d\rptstats_$Tag.htm" . -Force -ErrorAction SilentlyContinue
  Remove-Item "$d\MQL5\Experts\SpreadStats.mq5" -Force -ErrorAction SilentlyContinue
  Remove-Item "$d\MQL5\Experts\SpreadStats.ex5" -Force -ErrorAction SilentlyContinue
}

Copy-Item "$d\MQL5\Files\wstf_ea_diag.txt" . -Force -ErrorAction SilentlyContinue
Get-ChildItem "$env:APPDATA\MetaQuotes\Tester" -Recurse -Filter "wstf_ea_diag.txt" -ErrorAction SilentlyContinue | ForEach-Object { Copy-Item $_.FullName ("agent_" + $_.Name) -Force -ErrorAction SilentlyContinue }
"done"
if (-not $found) { exit 5 }
