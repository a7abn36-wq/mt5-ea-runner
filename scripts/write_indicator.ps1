# Writes the indicator source held in the INDICATOR_SOURCE repository secret
# to ind.mq5. It exists on the runner only for the length of the job.
$src = $env:INDICATOR_SOURCE
if ([string]::IsNullOrWhiteSpace($src)) { throw 'INDICATOR_SOURCE secret is empty' }
$src = $src.TrimStart([char]0xFEFF)
$enc = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText("$PWD\ind.mq5", $src, $enc)
"ind.mq5 written: $((Get-Item .\ind.mq5).Length) bytes"
