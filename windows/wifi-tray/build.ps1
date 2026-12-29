# Builds bin\WiFiTray.exe and bin\LeaveWindow.exe, then runs the tests. Uses the C# compiler included with Windows.
$ErrorActionPreference = 'Stop'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$bin = Join-Path $PSScriptRoot 'bin'
New-Item -ItemType Directory -Force $bin | Out-Null

Copy-Item (Join-Path $PSScriptRoot 'settings.ini') $bin -Force
$sources = 'Core.cs', 'Settings.cs', 'Dial.cs', 'Windows.cs', 'App.cs', 'Leaves.cs', 'ProjectReader.cs', 'LeaveWindow.cs' | ForEach-Object { Join-Path $PSScriptRoot "src\$_" }
$common = '/nologo', '/optimize+', '/warnaserror+', '/r:System.dll', '/r:System.Core.dll',
          '/r:System.Drawing.dll', '/r:System.Windows.Forms.dll', '/r:System.Management.dll'

& $csc $common /target:winexe /main:WiFiTray.Program "/out:$bin\WiFiTray.exe" "/win32manifest:$PSScriptRoot\src\app.manifest" $sources
if ($LASTEXITCODE -ne 0) { throw 'App build failed.' }

& $csc $common /target:winexe /main:WiFiTray.LeaveProgram "/out:$bin\LeaveWindow.exe" "/win32manifest:$PSScriptRoot\src\leaves.manifest" $sources
if ($LASTEXITCODE -ne 0) { throw 'Leave window build failed.' }

& $csc $common /target:exe /main:WiFiTray.Tests "/out:$bin\Tests.exe" $sources "$PSScriptRoot\tests\Tests.cs"
if ($LASTEXITCODE -ne 0) { throw 'Test build failed.' }

& "$bin\Tests.exe" $bin
if ($LASTEXITCODE -ne 0) { throw 'Tests failed.' }
Write-Host "Built $bin\WiFiTray.exe and LeaveWindow.exe" -ForegroundColor Green
