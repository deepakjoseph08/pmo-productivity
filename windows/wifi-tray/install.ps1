# Installs WiFi Tray and starts it at every sign-in. Asks for administrator approval once.
#   .\install.ps1              install or update
#   .\install.ps1 -Uninstall   remove the app and its sign-in task
param(
    [switch]$Uninstall,
    # The account that signs in. Passed to the elevated copy in case another admin approves it.
    [string]$UserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
)
$ErrorActionPreference = 'Stop'
$taskName = 'WiFiTray'
$target = Join-Path $env:ProgramFiles 'WiFiTray'
$exe = Join-Path $target 'WiFiTray.exe'
$settingsFile = Join-Path $target 'settings.ini'

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -UserSid $UserSid"
    if ($Uninstall) { $arguments += ' -Uninstall' }
    $process = Start-Process powershell.exe -Verb RunAs -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Setup failed. See $PSScriptRoot\bin\install.log" }
    if ($Uninstall) { Write-Host 'WiFi Tray removed.' } else { Write-Host 'WiFi Tray installed and running.' }
    return
}

try {
    if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $taskName
    }
    # Only the installed copy is stopped, never a process that merely has the same name.
    Get-Process WiFiTray -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | ForEach-Object {
        Stop-Process -Id $_.Id -Force
        Wait-Process -Id $_.Id -Timeout 10 -ErrorAction SilentlyContinue
    }

    if ($Uninstall) {
        if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
        }
        if (Test-Path $exe) { Remove-Item $exe }
        if (Test-Path $settingsFile) { Remove-Item $settingsFile }
        if ((Test-Path $target) -and -not (Get-ChildItem $target)) { Remove-Item $target }
        exit 0
    }

    # Program Files is writable only by administrators. This matters because the task runs
    # the EXE elevated: from a normal folder, any program could swap the file and gain admin.
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item (Join-Path $PSScriptRoot 'bin\WiFiTray.exe') $exe -Force
    # An update keeps the settings already there, so your own changes are not lost.
    if (-not (Test-Path $settingsFile)) { Copy-Item (Join-Path $PSScriptRoot 'settings.ini') $settingsFile }

    $action = New-ScheduledTaskAction -Execute $exe
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $UserSid
    $principal = New-ScheduledTaskPrincipal -UserId $UserSid -LogonType Interactive -RunLevel Highest
    # Task defaults would stop the app after 3 days and whenever the laptop is on battery.
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -Priority 5
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal `
        -Settings $settings -Description 'Starts the WiFi Tray countdown app at sign-in.' -Force | Out-Null
    Start-ScheduledTask -TaskName $taskName
    exit 0
}
catch {
    ($_ | Out-String) | Set-Content (Join-Path $PSScriptRoot 'bin\install.log') -Encoding UTF8
    exit 1
}
