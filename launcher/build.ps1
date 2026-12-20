$ErrorActionPreference = 'Stop'
$out = Join-Path $PSScriptRoot '..\dist'
[void][IO.Directory]::CreateDirectory($out)
$compiler = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$source = Join-Path $PSScriptRoot 'Launcher.cs'
$installer = Join-Path $PSScriptRoot '..\addons\godot_update\install.ps1'
$flags = @('/nologo','/platform:x64','/optimize+','/codepage:65001','/r:System.Net.Http.dll','/r:System.Web.Extensions.dll',"/resource:$installer,install.ps1")
& $compiler @flags /target:winexe "/out:$out\GodotUpdate.exe" $source
if ($LASTEXITCODE) { throw 'Launcher compilation failed' }
& $compiler @flags /target:exe /main:Checks "/out:$out\LauncherTests.exe" $source "$PSScriptRoot\Checks.cs"
if ($LASTEXITCODE) { throw 'Test compilation failed' }
& "$out\LauncherTests.exe"
if ($LASTEXITCODE) { throw 'Launcher tests failed' }
