param(
  [string]$Pair = 'XAUUSD',
  [int]$FromYear = 0,
  [int]$ToYear = 0,
  [string]$OutDir = 'hd'
)
$ErrorActionPreference = 'Stop'
# derive the year span from the requested window so a year HistData has not
# published yet cannot be asked for
if (-not $FromYear) {
  # always start at the first published year so one cache entry serves every window
  $FromYear = 2016
}
if (-not $ToYear) {
  $ToYear = if ($env:TODATE) { ([datetime]::ParseExact($env:TODATE, 'yyyy.MM.dd', $null)).Year } else { (Get-Date).Year }
}
"fetching years $FromYear .. $ToYear"
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
New-Item -ItemType Directory -Force $OutDir | Out-Null
for ($y = $FromYear; $y -le $ToYear; $y++) {
  $have = Get-ChildItem $OutDir -Filter "*_$y.csv" -ErrorAction SilentlyContinue
  if ($have) { "cached $y ($($have[0].Name))"; continue }
  $url = "https://www.histdata.com/download-free-forex-historical-data/?/ascii/1-minute-bar-quotes/$($Pair.ToLower())/$y"
  $ok = $false
  for ($try = 1; $try -le 3 -and -not $ok; $try++) {
    try {
      $page = Invoke-WebRequest -Uri $url -UserAgent $ua -SessionVariable sess -TimeoutSec 90
      $tk = ([regex]::Match($page.Content, 'name="tk"[^>]*value="([^"]+)"')).Groups[1].Value
      if (-not $tk) { throw "no form token on the $y page" }
      $body = @{ tk = $tk; date = "$y"; datemonth = "$y"; platform = 'ASCII'; timeframe = 'M1'; fxpair = $Pair }
      $zip = Join-Path $OutDir "$($Pair)_$y.zip"
      Invoke-WebRequest -Uri 'https://www.histdata.com/get.php' -Method POST -Body $body `
        -Headers @{ Referer = $url } -UserAgent $ua -WebSession $sess -OutFile $zip -TimeoutSec 300
      $len = (Get-Item $zip).Length
      if ($len -lt 50000) { throw "short download for $y ($len bytes)" }
      Expand-Archive -Path $zip -DestinationPath $OutDir -Force
      Remove-Item $zip -Force
      "fetched $y ($len bytes)"
      $ok = $true
    } catch {
      "attempt $try for $y failed: $($_.Exception.Message)"
      Start-Sleep 20
    }
  }
  if (-not $ok) { throw "HistData download failed for $y" }
}
$csv = Get-ChildItem $OutDir -Filter '*.csv'
"csv files: $($csv.Count) -> " + (($csv | ForEach-Object { $_.Name }) -join ', ')
$expected = $ToYear - $FromYear + 1
if ($csv.Count -lt $expected) { throw "only $($csv.Count) of $expected HistData csv files" }
