#Requires -Version 7.2
Set-StrictMode -Version Latest

$script:VersionPath = 'source/Version.props'

function Get-VersionPattern {
  param([ValidateSet('VersionPrefix', 'CompilerVersion', 'DebuggerVersion')][string]$Property)
  return [regex]"(<$Property\b[^>]*>)([^<]*)(</$Property>)"
}

function ConvertTo-VersionParts {
  param([Parameter(Mandatory)][string]$Value)

  if ($Value -notmatch '^\d+\.\d+\.\d+\.\d+$') {
    throw "Expected Major.Minor.Revision.Build, received '$Value'."
  }
  $parts = foreach ($part in $Value.Split('.')) {
    $number = 0
    if (-not [int]::TryParse($part, [ref]$number) -or $number -gt 65534) {
      throw 'Each version component must be between 0 and 65534.'
    }
    $number
  }
  return $parts
}

function Get-PropsVersion {
  param(
    [Parameter(Mandatory)][AllowEmptyString()][string]$Contents,
    [ValidateSet('VersionPrefix', 'CompilerVersion', 'DebuggerVersion')][string]$Property = 'VersionPrefix'
  )

  $prefixes = (Get-VersionPattern $Property).Matches($Contents)
  if ($prefixes.Count -ne 1) {
    throw "Expected exactly one $Property in the version properties file."
  }
  $value = $prefixes[0].Groups[2].Value
  $null = ConvertTo-VersionParts $value
  return $value
}

function Get-NextVersion {
  param(
    [Parameter(Mandatory)][string]$Current,
    [Parameter(Mandatory)][ValidateSet('develop', 'master')][string]$Branch,
    [string[]]$Baselines = @()
  )

  [int[]]$parts = ConvertTo-VersionParts $Current
  foreach ($baseline in $Baselines) {
    [int[]]$candidate = ConvertTo-VersionParts $baseline

    # Build continues across releases, including older tags where master reset it.
    $parts[3] = [Math]::Max($parts[3], $candidate[3])
    if ($candidate[0] -eq $parts[0] -and $candidate[1] -eq $parts[1]) {
      $parts[2] = [Math]::Max($parts[2], $candidate[2])
    }
  }

  # Master also advances Revision.
  if ($Branch -eq 'master') {
    $parts[2]++
  }

  # Both branches advance Build.
  $parts[3]++

  $version = $parts -join '.'
  $null = ConvertTo-VersionParts $version
  return $version
}

function Set-PropsVersion {
  param(
    [Parameter(Mandatory)][string]$Contents,
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][ValidateSet('develop', 'master')][string]$Branch,
    [ValidateSet('VersionPrefix', 'CompilerVersion', 'DebuggerVersion')][string]$Property = 'VersionPrefix'
  )

  $null = Get-PropsVersion $Contents $Property
  $null = ConvertTo-VersionParts $Version
  $updated = (Get-VersionPattern $Property).Replace($Contents, [System.Text.RegularExpressions.MatchEvaluator]{
    param($match)
    $match.Groups[1].Value + $Version + $match.Groups[3].Value
  })
  if ($Branch -eq 'master') {
    $updated = [regex]::Replace($updated,
      '(<VersionSuffix\b[^>]*>)[^<]*(</VersionSuffix>)', '$1$2')
  }
  return $updated
}

# Release history predates the central file. Missing debugger metadata is optional.
function Get-HistoricalVersion {
  param([string]$Directory, [string]$Commit, [string]$Property)

  $props = Invoke-VersionGit -Directory $Directory -Arguments @('show', "${Commit}:$script:VersionPath") -AllowFailure
  if ($props.ExitCode -eq 0) {
    return Get-PropsVersion $props.Output $Property }

  $legacyPath = switch ($Property)
  {
    'CompilerVersion' { 'source/Directory.Build.props' }
    default { return $null }
  }

  $legacy = Invoke-VersionGit -Directory $Directory -Arguments @('show', "${Commit}:$legacyPath") -AllowFailure
  if ($legacy.ExitCode -eq 0) {
    return Get-PropsVersion $legacy.Output }

  return $null
}

function Invoke-VersionGit {
  param(
    [Parameter(Mandatory)][string]$Directory,
    [Parameter(Mandatory)][string[]]$Arguments,
    [switch]$AllowFailure
  )

  $startInfo = [System.Diagnostics.ProcessStartInfo]::new('git')
  $startInfo.WorkingDirectory = $Directory
  $startInfo.UseShellExecute = $false
  $startInfo.CreateNoWindow = $true
  $startInfo.RedirectStandardOutput = $true
  $startInfo.RedirectStandardError = $true
  foreach ($argument in $Arguments) { $startInfo.ArgumentList.Add($argument) }

  $process = [System.Diagnostics.Process]::Start($startInfo)
  try {
    $outputTask = $process.StandardOutput.ReadToEndAsync()
    $errorTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $result = [pscustomobject]@{
      Output = $outputTask.GetAwaiter().GetResult().Trim()
      Error = $errorTask.GetAwaiter().GetResult().Trim()
      ExitCode = $process.ExitCode
    }
    if ($result.ExitCode -ne 0 -and -not $AllowFailure) {
      throw "git $($Arguments[0]) failed: $($result.Error) $($result.Output)"
    }
    return $result
  } finally {
    $process.Dispose()
  }
}

function Update-ZeroVersion {
  param(
    [Parameter(Mandatory)][ValidateSet('develop', 'master')][string]$Branch,
    [Parameter(Mandatory)][ValidatePattern('^[1-9]\d*$')][string]$PullRequest,
    [string]$Directory = (Get-Location).Path
  )

  $Directory = (Resolve-Path -LiteralPath $Directory).Path
  function Get-GitText {
    param([string[]]$GitArguments)
    (Invoke-VersionGit -Directory $Directory -Arguments $GitArguments).Output
  }

  # Only operate in a clean, disposable Actions checkout. Preserve user edits.
  if (Get-GitText @('status', '--porcelain')) { throw 'The checkout must be clean.' }
  $marker = "Zero-Version-PR: ${Branch}#$PullRequest"
  $remoteRef = "refs/remotes/origin/$Branch"
  $propsPath = Join-Path $Directory $script:VersionPath
  $null = Get-GitText @('config', 'user.name', 'github-actions[bot]')
  $null = Get-GitText @('config', 'user.email', '41898282+github-actions[bot]@users.noreply.github.com')

  # Develop bumps have no tags, so master also needs the latest develop version commit.
  $branches = @($Branch)
  if ($Branch -eq 'master') { $branches += 'develop' }
  $refs = foreach ($name in $branches) { "+refs/heads/${name}:refs/remotes/origin/$name" }

  for ($attempt = 0; $attempt -lt 12; $attempt++) {
    $null = Get-GitText (@('fetch', 'origin', '--tags') + $refs)
    $previous = Get-GitText @('log', $remoteRef, '--format=%H', '--max-count=1', "--grep=^${marker}$")
    if ($previous) {
      $version = Get-HistoricalVersion $Directory $previous 'CompilerVersion'
      $debuggerVersion = Get-HistoricalVersion $Directory $previous 'DebuggerVersion'
      if ($Branch -eq 'master' -and
        (Get-GitText @('rev-parse', "refs/tags/v${version}^{commit}")) -ne $previous) {
        throw "Release tag v$version does not point to the version commit."
      }
      $null = Get-GitText @('switch', '--detach', $previous)
      return [pscustomobject]@{ version = $version; debuggerVersion = $debuggerVersion; tag = "v$version"; commit = $previous; reused = $true }
    }

    $null = Get-GitText @('switch', '--detach', $remoteRef)
    $contents = [System.IO.File]::ReadAllText($propsPath)
    [string[]]$debuggerBaselines = @()
    [string[]]$baselines = @(
      (Get-GitText @('tag', '--list', 'v*')).Split("`n") |
        Where-Object { $_ -match '^v\d+\.\d+\.\d+\.\d+$' } |
        ForEach-Object { $_.Substring(1) }
    )
    # Compiler tags retain their meaning; other products use their own release metadata.
    foreach ($baseline in $baselines) {
      $taggedDebugger = Get-HistoricalVersion $Directory "v$baseline" 'DebuggerVersion'
      if ($taggedDebugger) { $debuggerBaselines += $taggedDebugger }
    }
    # Incoming merges can restore stale version metadata from another branch.
    foreach ($name in $branches) {
      $lastBump = Get-GitText @('log', "refs/remotes/origin/$name", '--first-parent', '--format=%H', '--max-count=1',
        "--grep=^Zero-Version-PR: ${name}#[0-9][0-9]*$")
      if ($lastBump) {
        $baselines += Get-HistoricalVersion $Directory $lastBump 'CompilerVersion'
        $previousDebugger = Get-HistoricalVersion $Directory $lastBump 'DebuggerVersion'
        if ($previousDebugger) { $debuggerBaselines += $previousDebugger }
      }
    }
    $version = Get-NextVersion -Current (Get-PropsVersion $contents 'CompilerVersion') -Branch $Branch -Baselines $baselines
    $debuggerVersion = Get-NextVersion -Current (Get-PropsVersion $contents 'DebuggerVersion') -Branch $Branch -Baselines $debuggerBaselines
    $contents = Set-PropsVersion -Contents $contents -Version $version -Branch $Branch -Property CompilerVersion
    $contents = Set-PropsVersion -Contents $contents -Version $debuggerVersion -Branch $Branch -Property DebuggerVersion
    [System.IO.File]::WriteAllText($propsPath, $contents)
    $null = Get-GitText @('add', '--', $script:VersionPath)
    $null = Get-GitText @('commit', '-m', "chore: bump compiler to v$version and debugger to v$debuggerVersion", '-m', $marker)
    $commit = Get-GitText @('rev-parse', 'HEAD')
    $tag = "v$version"
    $refspecs = @("HEAD:refs/heads/$Branch")
    if ($Branch -eq 'master') {
      # Publish the tag and version commit together, or neither of them.
      $null = Get-GitText @('tag', '-a', $tag, '-m', "Zero Compiler $tag")
      $refspecs += "refs/tags/$tag"
    }
    $push = Invoke-VersionGit -Directory $Directory -Arguments (@('push', '--atomic', 'origin') + $refspecs) -AllowFailure
    if ($push.ExitCode -eq 0) {
      return [pscustomobject]@{ version = $version; debuggerVersion = $debuggerVersion; tag = $tag; commit = $commit; reused = $false }
    }
    if ($Branch -eq 'master') { $null = Get-GitText @('tag', '-d', $tag) }
    if ($attempt -eq 11) { throw "Unable to push version after 12 attempts: $($push.Error)" }
    # Recalculate after competing merges rather than overwriting their commits.
    Start-Sleep -Milliseconds ([Math]::Min(500 * ($attempt + 1), 5000))
  }
}

Export-ModuleMember -Function ConvertTo-VersionParts, Get-PropsVersion, Get-NextVersion, Set-PropsVersion, Invoke-VersionGit, Update-ZeroVersion
