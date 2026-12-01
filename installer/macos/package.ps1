param(
  [Parameter(Mandatory)][string]$Cli,
  [Parameter(Mandatory)][string]$CompilerVersion,
  [Parameter(Mandatory)][string]$Destination
)

$ErrorActionPreference = 'Stop'
$work = Split-Path $Cli -Parent
$root = '/Library/SuessLabs/Zero'
$packageRoot = Join-Path $work 'pkg-cli'
New-Item -ItemType Directory "$packageRoot$root" -Force | Out-Null
Copy-Item "$Cli/*" "$packageRoot$root" -Recurse
& chmod 755 "$packageRoot$root/bin/zero"
if ($LASTEXITCODE -ne 0) { throw 'Cannot mark the compiler executable.' }
New-Item -ItemType Directory "$packageRoot/usr/local/bin" -Force | Out-Null
& ln -s "$root/bin/zero" "$packageRoot/usr/local/bin/zero"
if ($LASTEXITCODE -ne 0) { throw 'Cannot create the compiler symlink.' }

'<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><array/></plist>' |
  Set-Content "$work/component.plist" -Encoding utf8NoBOM
& pkgbuild --root $packageRoot --identifier 'com.suesslabs.zero.cli' --version $CompilerVersion --install-location / --component-plist "$work/component.plist" "$Destination/Zero.Cli-$CompilerVersion.pkg"
if ($LASTEXITCODE -ne 0) { throw 'pkgbuild failed' }