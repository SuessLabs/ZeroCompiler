# Zero compiler installers

The compiler package installs this layout.

```text
Zero/
  bin/zero.exe       # zero on Linux/macOS
  include/
  samples/
  docs/
```

Zero IDE is maintained and packaged in the [Zero.Ide repository](https://github.com/SuessLabs/Zero.Ide).
This repository builds the compiler, CLI, shared debugger library, Windows debugger backend, and their tests.

## Build

Use PowerShell 7, the .NET 10 SDK, and the host platform's Native AOT toolchain.
Run these commands from the repository root.

```powershell
./ud.ps1
./publish.ps1
./publish.ps1 -Runtime linux-x64
./publish.ps1 -Runtime linux-arm64
./publish.ps1 -Runtime osx-arm64
./publish.ps1 -Runtime osx-x64
```

Publish on the target operating system. Windows requires Visual Studio C++ and the Windows SDK.
Linux requires clang and native development libraries. macOS requires Apple's command line tools.

`publish.ps1` builds the compiler and debugger, validates samples, publishes the native CLI, and generates compiler installers.
Versions come from `source/Version.props`. Override them with `-CompilerVersion` and `-DebuggerVersion`.
`-Version` remains an alias for the compiler version. Local builds keep the checked-in version numbers.

```powershell
./publish.ps1 -CompilerVersion 0.2.3.0 -DebuggerVersion 0.2.3.0
./installer/build-installers.ps1 -Runtime win-x64 -StageOnly
./installer/build-installers.ps1 -CliPublishDirectory publish -MakeNsis path/to/makensis.exe
```

Installers and `SHA256SUMS` appear in `publish/`. Staged payloads use fresh directories under
`output/installers/<runtime>/`. Its `staging.json` records the compiler version, debugger version, and CLI payload path.
Checksums cover the installers produced for the current version and runtime.

`ud.ps1` downloads pinned NSIS or nFPM tools into the ignored `tools/` directory and verifies their SHA-256 hashes.
Subsequent runs reuse verified downloads. macOS uses the installed `pkgbuild` and `clang` tools.
Dependency versions and hashes are recorded in `installer/dependencies.json`.

## Windows

NSIS produces `Zero.Cli-<version>-win-x64-Setup.exe`.
The default installation root is `C:\Program Files\SuessLabs\Zero`.
Setup offers an optional system PATH entry for the compiler.
Its update checker reads compiler releases from `SuessLabs/ZeroCompiler`.

The installer retains checks for an existing standalone IDE sharing the installation root.
It blocks relocating the compiler away from that root or uninstalling its required CLI while the IDE is installed.
The uninstall manifest removes packaged compiler files and preserves files created by the user.

## Linux

nFPM produces `zero-cli-<version>-<runtime>.deb` and `.rpm`.
Files install under `/opt/suesslabs/zero`, with `/usr/bin/zero` pointing to the compiler.
The packages declare the native CLI's C/C++ runtime and zlib dependencies.

## macOS

Apple's `pkgbuild` produces `Zero.Cli-<version>.pkg`.
It installs under `/Library/SuessLabs/Zero` and creates `/usr/local/bin/zero`.
The package contains the command-line compiler, headers, samples, and documentation.

## Automated checks

```powershell
./installer/tests/test-update-check.ps1
./installer/tests/test-packaging.ps1
```

The packaging checks verify Linux and macOS package descriptions with simulated packaging tools.
Generate native installers on their respective host platforms to validate the actual packaging toolchain.