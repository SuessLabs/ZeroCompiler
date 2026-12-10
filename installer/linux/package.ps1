param(
  [Parameter(Mandatory)][string]$Cli,
  [Parameter(Mandatory)][string]$CompilerVersion,
  [Parameter(Mandatory)][string]$Runtime,
  [Parameter(Mandatory)][string]$Destination,
  [string]$Nfpm = 'nfpm'
)

$ErrorActionPreference = 'Stop'
$architecture = if ($Runtime -eq 'linux-arm64') { 'arm64' } else { 'amd64' }
$root = '/opt/suesslabs/zero'
$contents = @(Get-ChildItem $Cli -File -Recurse | ForEach-Object {
  $relative = [IO.Path]::GetRelativePath($Cli, $_.FullName).Replace('\', '/')
  $mode = if ($relative -eq 'bin/zero' -or $relative.EndsWith('.so')) { 493 } else { 420 }
  @{ src = $_.FullName; dst = "$root/$relative"; file_info = @{ mode = $mode } }
})
$contents += @{ src = "$root/bin/zero"; dst = '/usr/bin/zero'; type = 'symlink' }

$config = @{
  name = 'zero-cli'; arch = $architecture; platform = 'linux'
  version = $CompilerVersion; version_schema = 'none'
  maintainer = 'SuessLabs'; description = 'Zero command-line compiler'; license = 'Apache-2.0'
  contents = $contents
  overrides = @{
    deb = @{ depends = @('libc6', 'libgcc-s1', 'libstdc++6', 'zlib1g') }
    rpm = @{ depends = @('glibc', 'libgcc', 'libstdc++', 'zlib') }
  }
}
$configPath = Join-Path (Split-Path $Cli -Parent) 'cli.nfpm.json'
$config | ConvertTo-Json -Depth 12 | Set-Content $configPath -Encoding utf8NoBOM
foreach ($format in @('deb', 'rpm')) {
  & $Nfpm package --config $configPath --packager $format --target (Join-Path $Destination "zero-cli-$CompilerVersion-$Runtime.$format")
  if ($LASTEXITCODE -ne 0) { throw "nFPM $format packaging failed" }
}