param([switch]$Check, [switch]$Log)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$cli = (Get-Command firebase.cmd).Source
$env:BILLSPLIT_CLI_LIB = Join-Path (Split-Path $cli) 'node_modules/firebase-tools/lib'
if (-not (Test-Path -LiteralPath $env:BILLSPLIT_CLI_LIB)) {
  throw 'Install firebase-tools globally and run firebase login first.'
}
$arguments = @('src/main.js')
if ($Check) { $arguments += '--check' }
if ($Log) {
  $logPath = Join-Path $PSScriptRoot 'sender.log'
  if ((Test-Path -LiteralPath $logPath) -and (Get-Item -LiteralPath $logPath).Length -gt 1MB) {
    Move-Item -LiteralPath $logPath -Destination (Join-Path $PSScriptRoot 'previous.log') -Force
  }
  $errorLog = Join-Path $PSScriptRoot 'sender-error.log'
  Add-Content -LiteralPath $logPath -Encoding Unicode -Value "$(Get-Date -Format o) Starting BillSplit sender"
  & node @arguments 1>> $logPath 2>> $errorLog
} else {
  & node @arguments
}
exit $LASTEXITCODE
