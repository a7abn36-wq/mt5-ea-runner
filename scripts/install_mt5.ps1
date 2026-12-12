$ErrorActionPreference = 'Stop'
Invoke-WebRequest https://download.mql5.com/cdn/web/metaquotes.software.corp/mt5/mt5setup.exe -OutFile mt5setup.exe
"installer: $((Get-Item .\mt5setup.exe).Length) bytes"
Start-Process .\mt5setup.exe -ArgumentList '/auto' -Wait -NoNewWindow
Start-Sleep 30
if (-not (Test-Path 'C:\Program Files\MetaTrader 5\terminal64.exe')) { throw 'MT5 terminal64.exe not found after install' }
"MT5 installed"
