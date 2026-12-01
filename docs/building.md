# Build Zero

For compiler installers, see [Installer builds](../installer/README.md).
These use the shared `Zero/bin`, `Zero/include`, `Zero/samples`, and `Zero/docs` layout.

With PowerShell 7, run `./ud.ps1` to fetch pinned packaging tools into the
Git-ignored `tools/` folder. Run `./publish.ps1` to prepare those dependencies,
run `build.ps1` (including sample validation), and generate the compiler installer in
`publish/`. Installer staging stays under `output/installers/`. Subsequent runs
reuse verified cached downloads. Neither script installs the generated packages.

## Building the Native compiler

Run `.\build.bat` (or `.\build.ps1`) to build the solution and publish a
self-contained Native AOT compiler as `publish\zero.exe`, with the contents of
`samples` copied into `publish\samples`
and the shared `.zh` headers copied into `publish\include`.
Headers retain their platform subfolders: `windows` contains working PE imports;
`linux` contains draft declarations/reference files for future ELF support.

The compiler command is `zero.exe` on Windows and `zero` on Linux/macOS.

Compiling requires the .NET 10 SDK and Visual Studio's **Desktop development with C++**
workload, including the Windows SDK. The published executable runs without an
installed .NET runtime.

The default is Release with size optimization. Native AOT removes JIT startup
work, while trimming removes unused code. Release also omits stack trace metadata
and debug symbols, and uses resource keys for runtime exception messages to save
space; compiler-authored error messages remain readable. The ordinary managed
build outputs remain under `output\Zero.Cli\Release`.

Use `.\build.bat -OptimizationPreference Speed` to favor execution speed over
size, or `-Runtime win-arm64` when building for Windows ARM64 with the corresponding
native toolchain. `-Configuration Debug` keeps debug symbols and stack traces.
Size and maximum execution speed are competing optimization goals.
Each build replaces the published compiler for the selected runtime in the same
`publish` folder.

## Sample validation

Every `build.ps1` / `build.bat` run compiles all `.zasm` files under `samples`,
including subfolders, after building the solution and before Native AOT publishing.
Linux samples declare `#TARGET linux-x64` and produce extensionless ELF64 output;
unmarked samples retain Windows x86 PE32 output with `.exe` extensions.
The build fails if any sample fails. Generated sample executables go to
`output\samples\Release` (or `Debug`), preserving subfolder paths. Samples are
compiled without launching them, so MessageBox samples require no interaction.
The validator supplies the repository's `include` directory to the managed
compiler with `-I`. Tests copy the shared headers beside their compiler output.
See [Using included files](zasm/ZASM-Include-Files.md) for syntax and search order.

After building the solution, run the validator separately with:

```powershell
.\validate-samples.ps1
.\validate-samples.ps1 -Configuration Debug
```

The validator reports every failing file and returns a nonzero exit code on
failure. `-SamplesDirectory`, `-OutputDirectory`, and `-CompilerPath` can override
the defaults; the compiler path must point to the managed `zero.dll`.

Unit tests also discover and compile every sample automatically. Sources are
embedded in the test assembly during build, so renamed/deleted samples do not
linger in discovery and new samples need no manually maintained test list:

```powershell
dotnet test source/Zero.Tests/Zero.Tests.csproj --configuration Release
```

These compilation tests run on any OS supported by .NET. Existing console-output
tests still execute selected samples on Windows to check their behavior.
Native Linux x86-64 runtime tests run under Linux/WSL and skip other hosts. The
PowerShell-only Linux CI workflow runs the tests, validates all sample formats,
and inspects/executes `linux64-cli-01-hello` on Ubuntu. See [Linux x64](linux64.md).

### Warning - LinuxRuntimeTests

`LinuxRuntimeTests` runs without test parallelization. Concurrent fork/exec calls
can briefly inherit another test's open executable writer, causing Linux to
reject an otherwise complete output with `ETXTBSY` ("Text file busy"). See the
[.NET runtime investigation](https://github.com/dotnet/runtime/issues/58964).
The Linux workflow also captures TRX results and aborts a test host after two
minutes without test progress, so a real hang produces diagnostics.

## Build version

Edit the compiler and debugger versions in `source/Version.props`:

| Property | Projects | Version at centralization |
| --- | --- | --- |
| `CompilerVersion` | `Zero`, `Zero.Cli`, and compiler tests | `0.2.0.100` |
| `DebuggerVersion` | `Zero.Dbg`, `Zero.Dbg.WinPe`, debugger tests and AOT smoke project | `0.2.0.3` |

All use `Major.Minor.Revision.Build`. `Directory.Build.props` imports the central
file, which selects the appropriate `VersionPrefix` for each project. The SDK
derives numeric assembly/file versions and the informational version from it.
An optional SDK `VersionSuffix` applies to all products; the release workflow
clears any suffix declared in the central file on `master`.
`Zero.Version` and the CLI banner read the library's generated
informational version, including commit metadata when the SDK supplies it.

CI/CD can supply a complete version without modifying source files:

```powershell
.\build.bat -CompilerVersion 0.2.0.101-ci.123 -DebuggerVersion 0.2.0.4-ci.123

# Or publish a stable release:
.\build.ps1 -CompilerVersion 0.2.1.0 -DebuggerVersion 0.2.1.0
```

Please see [builds-AutoVersioning.md](builds-AutoVersioning.md) for more information on automatic-versioning on PRs.

The build script passes the independent versions to solution build and native
publish. `-Version` remains an alias for `-CompilerVersion` and does not override
the debugger version. `publish.ps1` accepts the same two version
parameters. Direct `dotnet` commands can use
`-p:CompilerVersion=0.2.0.101-ci.123 -p:DebuggerVersion=0.2.0.4-ci.123`.
The standard SDK `-p:Version=...` or `VersionPrefix`/`VersionSuffix` properties
remain available when intentionally applying the same override to every project.
Pass the same properties when
building, testing, and publishing in separate CI steps. The public `Zero.Version`
member is now a static property rather than a compile-time constant.
Versions increment only on merged PRs into `develop` or `master`; local builds
do not change them. IDE builds and releases are maintained in the [Zero.Ide repository](https://github.com/SuessLabs/Zero.Ide).

## Running Samples

### Console Assembly Sample

From a PowerShell terminal in the repository root, build the compiler, compile
the Windows x86 assembly sample, and run the resulting executable:

```powershell
# Compile Zero Assembly (ZASM)
.\build.bat
.\publish\zero.exe publish\samples\Windows\win-cli-03-console-write.zasm publish\win-cli-03-console-write.exe

# Run it
.\publish\win-cli-03-console-write.exe
```

The program prints `Hello from Zero!` followed by a newline and exits with code 0
(or code 1 if writing fails). It uses `#IMPORT` to call the Windows functions
`GetStdHandle`, `WriteFile`, and `ExitProcess`. The message is stored as numeric
ASCII bytes because `DB` currently accepts numeric operands. Run it from an
existing terminal to keep the output visible.
