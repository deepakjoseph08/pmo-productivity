# Installs WiFi Tray and starts it at every sign-in. Asks for administrator approval once.
#   .\install.ps1              install or update
#   .\install.ps1 -Uninstall   remove the app and its two tasks
param(
    [switch]$Uninstall,
    # The account that signs in. Passed to the elevated copy in case another admin approves it.
    [string]$UserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
)
$ErrorActionPreference = 'Stop'
$taskName = 'WiFiTray'
$leaveTask = 'WiFiTrayLeaves'
$target = Join-Path $env:ProgramFiles 'WiFiTray'
$exe = Join-Path $target 'WiFiTray.exe'
$leaveExe = Join-Path $target 'LeaveWindow.exe'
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
    Get-Process WiFiTray, LeaveWindow -ErrorAction SilentlyContinue | Where-Object { $_.Path -in $exe, $leaveExe } | ForEach-Object {
        Stop-Process -Id $_.Id -Force
        Wait-Process -Id $_.Id -Timeout 10 -ErrorAction SilentlyContinue
    }

    if ($Uninstall) {
        if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
        }
        if (Get-ScheduledTask -TaskName $leaveTask -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $leaveTask -Confirm:$false
        }
        if (Test-Path $exe) { Remove-Item $exe }
        if (Test-Path $leaveExe) { Remove-Item $leaveExe }
        if (Test-Path $settingsFile) { Remove-Item $settingsFile }
        if ((Test-Path $target) -and -not (Get-ChildItem $target)) { Remove-Item $target }
        exit 0
    }

    # Program Files is writable only by administrators. This matters because the task runs
    # the EXE elevated: from a normal folder, any program could swap the file and gain admin.
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item (Join-Path $PSScriptRoot 'bin\WiFiTray.exe') $exe -Force
    Copy-Item (Join-Path $PSScriptRoot 'bin\LeaveWindow.exe') $leaveExe -Force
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

    # The leave window has its own task with normal rights (Limited) and no trigger: the tray app
    # starts it on request. MS Project must not run as administrator.
    # Parallel lets a second click start a second copy, which only brings the open window forward.
    $leaveAction = New-ScheduledTaskAction -Execute $leaveExe
    $leavePrincipal = New-ScheduledTaskPrincipal -UserId $UserSid -LogonType Interactive -RunLevel Limited
    $leaveSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances Parallel -Priority 5
    Register-ScheduledTask -TaskName $leaveTask -Action $leaveAction -Principal $leavePrincipal `
        -Settings $leaveSettings -Description 'Opens the leave window for WiFi Tray.' -Force | Out-Null

    Start-ScheduledTask -TaskName $taskName
    exit 0
}
catch {
    ($_ | Out-String) | Set-Content (Join-Path $PSScriptRoot 'bin\install.log') -Encoding UTF8
    exit 1
}
