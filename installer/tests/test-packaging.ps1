#Requires -Version 7.2
$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('zero-cli-packaging-' + [guid]::NewGuid().ToString('N'))
$cli = Join-Path $fixture 'cli'
$destination = Join-Path $fixture 'packages'
New-Item -ItemType Directory -Path "$cli/bin", "$cli/include", $destination -Force | Out-Null
Set-Content "$cli/bin/zero" 'compiler fixture'
Set-Content "$cli/include/example.zh" '; header fixture'

# Capture packaging tool calls so the platform payloads can be checked on any host.
$packageCalls = [Collections.Generic.List[object]]::new()
function Test-Nfpm {
  $configPath = $args[[array]::IndexOf($args, '--config') + 1]
  $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
  if ($config.name -ne 'zero-cli' -or $config.version -ne '1.2.3.4') { throw 'Incorrect Linux package identity.' }
  if ($config.contents.dst -notcontains '/usr/bin/zero' -or
      $config.contents.dst -notcontains '/opt/suesslabs/zero/bin/zero') { throw 'Compiler paths are missing.' }
  if ($config.contents.dst -match '/ide/|/applications/' -or
      $config.overrides.deb.depends -match 'zero-cli|libx11') { throw 'Unexpected desktop payload or dependencies.' }
  $packageCalls.Add($config)
  Set-Content -LiteralPath $args[-1] 'package fixture'
  $global:LASTEXITCODE = 0
}
function chmod { $global:LASTEXITCODE = 0 }
function ln { $global:LASTEXITCODE = 0 }
function pkgbuild {
  if ($args[[array]::IndexOf($args, '--identifier') + 1] -ne 'com.suesslabs.zero.cli') {
    throw 'Incorrect macOS package identity.'
  }
  $packageCalls.Add(@($args))
  Set-Content -LiteralPath $args[-1] 'package fixture'
  $global:LASTEXITCODE = 0
}

try {
  foreach ($runtime in @('linux-x64', 'linux-arm64')) {
    & "$PSScriptRoot/../linux/package.ps1" -Cli $cli -CompilerVersion '1.2.3.4' -Runtime $runtime -Destination $destination -Nfpm Test-Nfpm
  }
  if (($packageCalls.arch -join ',') -ne 'amd64,amd64,arm64,arm64') { throw 'Incorrect Linux architectures.' }
  & "$PSScriptRoot/../macos/package.ps1" -Cli $cli -CompilerVersion '1.2.3.4' -Destination $destination
  if ($packageCalls.Count -ne 5) { throw 'Unexpected number of compiler package operations.' }
  if (@(Get-ChildItem -LiteralPath $destination -File).Count -ne 5) { throw 'Expected four Linux packages and one macOS package.' }
  Write-Host 'Compiler packaging checks passed for Linux x64, Linux Arm64, and macOS payloads.'
}
finally {
  $resolved = (Resolve-Path -LiteralPath $fixture).Path
  $parent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([IO.Path]::DirectorySeparatorChar)
  if ([IO.Path]::GetDirectoryName($resolved) -ne $parent -or
      ![IO.Path]::GetFileName($resolved).StartsWith('zero-cli-packaging-')) { throw 'Unexpected fixture path.' }
  Remove-Item -LiteralPath $resolved -Recurse -Force
}
