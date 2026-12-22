# Builds - Auto Versioning

## Automatic versions and releases

`.github/workflows/version-and-release.yml` runs after a pull request is merged
into `develop` or `master`. Closing a PR without merging it, or pushing directly
to a branch, does not increment the version.

| Merged into | Version update | Example | Published output |
| --- | --- | --- | --- |
| `develop` | Increment Build | `0.0.2.10` → `0.0.2.11` | Version commit only |
| `master` | Increment Revision and Build | `0.0.2.11` → `0.0.3.12` | Version commit, `v0.0.3.12` tag, and GitHub Release |

All product versions live in `source/Version.props`. The version commit updates
two independent values together:

| Projects | Property | Version at centralization |
| --- | --- | --- |
| `Zero` and `Zero.Cli` | `CompilerVersion` | `0.2.0.100` |
| `Zero.Dbg` and `Zero.Dbg.WinPe` | `DebuggerVersion` | `0.2.0.3` |

Both follow the branch rules above, using their own current version. For
example, a merge into `develop` advances the compiler/CLI to `0.2.0.101` and the
debugger to `0.2.0.4`. A subsequent merge into `master` advances the compiler
to `0.2.1.102` and the debugger to `0.2.1.5`.
Tests and debugger backends inherit their product's version. Local Visual Studio
builds, `dotnet build`, tests, and publishing do not increment versions.

Master releases have no prerelease suffix. Major and Minor remain manual
decisions. Each product increments its highest known Build across versions.
Revision follows the highest Revision within the current Major and Minor.
The workflow checks the current properties, release tags and the branch's last
version commit. Since develop builds are untagged, master also checks the
latest develop version commit.
The debugger baselines come from their own metadata in those commits,
never from the compiler's tag number. Release history using the former version
file locations, or predating independent product versions, is supported.

On `master`, the workflow builds and tests the tagged commit, then publishes
generated release notes and `zero-v{Major}.{Minor}.{Revision}.{Build}-win-x64.zip`.
The ZIP contains the native `zero.exe`, headers, and samples. The release also
includes the compiler installer and its `SHA256SUMS` file. A failed build/test
leaves the version commit and tag in place but does not create the Release;
rerun the failed workflow to retry. Reruns reuse the same PR's version and tag,
and an existing Release's ZIP is replaced rather than creating another Release.
Tags and release archive names continue to use the compiler/CLI version. The
workflow supplies `CompilerVersion` and `DebuggerVersion`
separately so the release build preserves each product's version. Its outputs
include `version` (compiler/CLI) and `debugger_version`.

The IDE's versions, tests, installers, and releases are maintained in the
[Zero.Ide repository](https://github.com/SuessLabs/Zero.Ide).

Competing merge runs use retrying fast-forward pushes; master's tag and version
commit are pushed atomically. Runs are not grouped with Actions concurrency,
because its pending-run replacement can drop a merge event. Each version
component is limited to 65534 for compatibility with .NET assembly versions.

### Repository setup

1. Merge the workflow and its scripts into the default branch and retain them
   on both `develop` and `master`. The `pull_request_target` trigger uses trusted
   base-branch workflow code, and the job checks out the merged base branch.
2. Allow the workflow's `contents: write` permission. The default `GITHUB_TOKEN`
   is sufficient when the target branch and version tags allow workflow pushes.
3. If branch/tag rules require a specific bypass identity, configure that identity
   and store its repository-write token as the optional `VERSION_TOKEN` Actions
   secret. Both checkout/push and Release creation use this token when supplied.
   A token alone does not bypass branch protection or required checks.

The native build is part of this workflow because pushes and Releases created
with `GITHUB_TOKEN` do not trigger additional workflows automatically.

Run the automation tests locally with:

```powershell
pwsh -NoProfile -File .github/scripts/test-version.ps1
```

These tests use disposable local repositories and never push to GitHub.
The scripts require PowerShell 7.2 or later and Git. The workflow uses PowerShell
for checkout, SDK installation, version updates, testing, and release packaging;
it has no Node.js scripts or JavaScript-based action dependencies.
