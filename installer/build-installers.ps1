#Requires -Version 7.0
[CmdletBinding()]
param(
  [ValidateSet('win-x64', 'linux-x64', 'linux-arm64', 'osx-x64', 'osx-arm64')]
  [string]$Runtime = 'win-x64',
  [ValidateSet('Release', 'Debug')][string]$Configuration = 'Release',
  [string]$CompilerVersion,
  [string]$DebuggerVersion,
  [string]$MakeNsis,
  [string]$Nfpm,
  [string]$Destination,
  [string]$CliPublishDirectory,
  [ValidateSet('Size', 'Speed')][string]$OptimizationPreference = 'Size',
  [switch]$StageOnly
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. (Join-Path $PSScriptRoot 'dependencies.ps1')
if (!$Destination) { $Destination = Join-Path $repo 'publish' }
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
$stagingDirectory = Join-Path $repo "output/installers/$Runtime"

# Fresh staging avoids shipping files left over from a different runtime or version.
$work = Join-Path $stagingDirectory ([guid]::NewGuid().ToString('N'))
$cli = Join-Path $work 'cli'

$versions = @()

if ($CompilerVersion) { $versions += "-p:CompilerVersion=$CompilerVersion" }
if ($DebuggerVersion) { $versions += "-p:DebuggerVersion=$DebuggerVersion" }

function Invoke-Checked([string]$Command, [string[]]$Arguments)
{
  & $Command @Arguments
  if ($LASTEXITCODE -ne 0) { throw "$Command failed with exit code $LASTEXITCODE" }
}

function Read-Version([string]$Project)
{
  $result = & dotnet msbuild (Join-Path $repo "source/$Project/$Project.csproj") -nologo -getProperty:Version @versions
  if ($LASTEXITCODE -ne 0) { throw "Cannot read $Project version" }
  return ($result -join '').Trim()
}

function Copy-Content([string]$Folder, [string]$Target)
{
  foreach ($file in Get-ChildItem -LiteralPath $Folder -File -Recurse)
  {
    $relative = [IO.Path]::GetRelativePath($Folder, $file.FullName)

    # Never package local IDE build products or documentation build/cache folders.
    if ($relative -match '(^|[\\/])(\.zeroide|\.git|_site|backup|obj|bin)([\\/]|$)' -or
        $file.Extension -in @('.exe', '.dll', '.pdb', '.bin', '.o', '.csv')) { continue }

    $targetPath = Join-Path $Target $relative
    New-Item -ItemType Directory (Split-Path $targetPath -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $file.FullName -Destination $targetPath
  }
}

$CompilerVersion = Read-Version 'Zero.Cli'
$DebuggerVersion = Read-Version 'Zero.Dbg'

# Numeric Windows versions are also used for safe upgrade comparisons.
foreach ($version in @($CompilerVersion, $DebuggerVersion))
{
  if ($version -notmatch '^\d+\.\d+\.\d+(\.\d+)?$') {
    throw 'Installer versions must have three or four numeric components. Pass stable CompilerVersion and DebuggerVersion values.'
  }
}

$windows = $Runtime.StartsWith('win-')

if (($windows -and !$IsWindows) -or ($Runtime.StartsWith('linux-') -and !$IsLinux) -or ($Runtime.StartsWith('osx-') -and !$IsMacOS)) {
  throw 'Build installers on the target operating system (Native AOT requires a native toolchain).'
}

$rawCli = Join-Path $work 'publish-cli'
if (!$StageOnly)
{
  if ($windows)
  {
    if (!$MakeNsis) { $MakeNsis = (Get-ZeroToolDefinition 'nsis').Executable }
    if (!(Get-Command $MakeNsis -CommandType Application -ErrorAction SilentlyContinue)) { throw 'NSIS is missing. Run ./ud.ps1 first, or pass -MakeNsis.' }
  }
  elseif ($IsLinux)
  {
    if (!$Nfpm) { $Nfpm = (Get-ZeroToolDefinition 'nfpm').Executable }
    if (!(Get-Command $Nfpm -CommandType Application -ErrorAction SilentlyContinue)) { throw 'nFPM is missing. Run ./ud.ps1 first, or pass -Nfpm.' }
  }
}
New-Item -ItemType Directory $destination -Force | Out-Null
if ($CliPublishDirectory)
{
  $rawCli = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CliPublishDirectory)
  $cliName = if ($windows) { 'zero.exe' } else { 'zero' }
  if (!(Test-Path -LiteralPath (Join-Path $rawCli $cliName) -PathType Leaf)) { throw "Published CLI not found in $rawCli. Run build.ps1 first." }
}
else
{
  Invoke-Checked 'dotnet' (@('publish', (Join-Path $repo 'source/Zero.Cli/Zero.Cli.csproj'), '-c', $Configuration,
    '-r', $Runtime, '--self-contained', 'true', '-o', $rawCli, '--disable-build-servers', '--maxcpucount:1', "-p:OptimizationPreference=$OptimizationPreference") + $versions)
}

New-Item -ItemType Directory -Path "$cli/bin", "$cli/docs" -Force | Out-Null

$extension = if ($windows) { '.exe' } else { '' }
Copy-Item -LiteralPath "$rawCli/zero$extension" -Destination "$cli/bin/zero$extension"

foreach ($folder in @('include', 'samples'))
{
  Copy-Content (Join-Path $repo $folder) (Join-Path $cli $folder)
}

# Ship source documentation and its images, without site build/cache folders.
Copy-Content (Join-Path $repo 'docs') "$cli/docs/compiler"
Copy-Item -LiteralPath (Join-Path $repo 'LICENSE') -Destination "$cli/docs/LICENSE.txt"
Copy-Item -LiteralPath (Join-Path $repo 'readme.md') -Destination "$cli/docs/readme.md"

if ($windows)
{
  Copy-Item "$PSScriptRoot/windows/Set-ZeroPath.ps1" "$cli/bin/Set-ZeroPath.ps1"
}

@{ Runtime = $Runtime; CompilerVersion = $CompilerVersion; DebuggerVersion = $DebuggerVersion; Cli = $cli } |
  ConvertTo-Json | Set-Content "$stagingDirectory/staging.json" -Encoding utf8

if ($StageOnly)
{
  Write-Output "Staged payloads: $work"; return
}

if ($windows)
{
  # Generate an uninstall manifest for this CLI payload only.
  $commands = @(Get-ChildItem $cli -File -Recurse | ForEach-Object {
    $relative = [IO.Path]::GetRelativePath($cli, $_.FullName).Replace('/', '\').Replace('$', '$$')
    'Delete "$INSTDIR\' + $relative + '"'
  })
  $commands += @(Get-ChildItem $cli -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object {
    'RMDir "$INSTDIR\' + [IO.Path]::GetRelativePath($cli, $_.FullName).Replace('/', '\').Replace('$', '$$') + '"'
  })
  $commands | Set-Content "$work/uninstall-cli.nsh" -Encoding utf8
  $cliSetup = Join-Path $destination "Zero.Cli-$CompilerVersion-$Runtime-Setup.exe"
  Invoke-Checked $MakeNsis @('/V3', "/DCLI_VERSION=$CompilerVersion", "/DSTAGE=$work",
    "/DOUTPUT=$cliSetup", "$PSScriptRoot/windows/cli.nsi")
  $installerPaths = @($cliSetup)
}
elseif ($IsLinux)
{
  & "$PSScriptRoot/linux/package.ps1" -Cli $cli -CompilerVersion $CompilerVersion -Runtime $Runtime -Destination $destination -Nfpm $Nfpm
  $installerPaths = @('deb', 'rpm') | ForEach-Object {
    Join-Path $destination "zero-cli-$CompilerVersion-$Runtime.$_"
  }
}
else
{
  # MacOS
  & "$PSScriptRoot/macos/package.ps1" -Cli $cli -CompilerVersion $CompilerVersion -Destination $destination
  $installerPaths = @(Join-Path $destination "Zero.Cli-$CompilerVersion.pkg")
}

$installerPaths | ForEach-Object {
  $hash = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash.ToLowerInvariant()
  "$hash  $([IO.Path]::GetFileName($_))"
} | Set-Content "$destination/SHA256SUMS" -Encoding utf8

Write-Output "Installers: $destination"
