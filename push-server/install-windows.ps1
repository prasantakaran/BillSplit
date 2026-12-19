# Run as the current Windows user. No password or service-account file is stored.
$ErrorActionPreference = 'Stop'
$taskName = 'BillSplit Push Sender'
$account = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$script = Join-Path $PSScriptRoot 'start.ps1'
$exe = Join-Path $PSHOME 'powershell.exe'
if (-not (Test-Path -LiteralPath $exe)) { $exe = (Get-Command powershell.exe).Source }
if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
  throw "A task named $taskName already exists. Check it in Task Scheduler."
}
$action = New-ScheduledTaskAction -Execute $exe -WorkingDirectory $PSScriptRoot -Argument (
  '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "' + $script + '" -Log'
)
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $account
$principal = New-ScheduledTaskPrincipal -UserId $account -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 10 -RestartInterval (New-TimeSpan -Minutes 2) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $taskName -Description 'Send BillSplit room expense alerts through Firebase Cloud Messaging.' -Action $action -Trigger $trigger -Settings $settings -Principal $principal | Out-Null
Start-ScheduledTask -TaskName $taskName
