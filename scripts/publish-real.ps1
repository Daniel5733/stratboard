# Publishes the strategies in data/strategies.json (built by real-strategies.mjs)
# to the Stratboard realm on the Onyx testnet. Asks for the gnokey password once.
#
#   powershell -ExecutionPolicy Bypass -File scripts\publish-real.ps1
param(
  [string]$Key = "stratboard",
  [string]$Realm = "gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard",
  [string]$Remote = "https://rpc.latest.testnets.gno.land:443",
  [string]$ChainId = "onyx-1"
)
$ErrorActionPreference = "Stop"
$gnokey = Join-Path $env:USERPROFILE "go\bin\gnokey.exe"
$root = Split-Path -Parent $PSScriptRoot
$strategies = Get-Content (Join-Path $root "data\strategies.json") -Raw | ConvertFrom-Json

$secure = Read-Host "gnokey password for '$Key'" -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))

foreach ($s in $strategies) {
  Write-Host "`n== $($s.name)"
  $plain | & $gnokey maketx call -insecure-password-stdin `
    -pkgpath $Realm -func Publish `
    -args $s.name -args $s.market -args $s.periodsPerYear -args $s.returns -args $s.dataHash -args $s.notes `
    -gas-fee 10000000ugnot -gas-wanted 100000000 -broadcast -chainid $ChainId -remote $Remote $Key 2>&1 |
    Select-String -Pattern "OK!|GAS USED|Error|error|panic" | ForEach-Object { $_.Line }
}
$plain = $null
Write-Host "`nDone. Board: https://onyx.testnets.gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard"
