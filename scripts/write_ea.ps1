# Writes the expert source held in the EA_SOURCE repository secret to ea.mq5.
# The source exists on the runner only for the length of the job and is never
# committed: it is deleted at the end of tester.ps1.
$src = $env:EA_SOURCE
if ([string]::IsNullOrWhiteSpace($src)) { throw 'EA_SOURCE secret is empty' }
$src = $src.TrimStart([char]0xFEFF)
$enc = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText("$PWD\ea.mq5", $src, $enc)
$f = Get-Item .\ea.mq5
"ea.mq5 written: $($f.Length) bytes"
