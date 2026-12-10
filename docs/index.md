---
layout: default
title: Zero Compiler
---

# Zero Compiler

Zero is a compiler project for the Zero programming language and **Zero Assembly
(ZASM)**. ZASM is the working assembly language today: write x86 instructions,
define data, share headers, call Windows DLL functions, or use Linux syscalls.

![](images/zero-logo.png)

> Higher-level Zero language (`.zsrc`) is under redesign.\
> See, [Coming Soon](#coming-soon).

[Download Zero](https://github.com/SuessLabs/ZeroCompiler/releases/latest) ·
[Getting started](#getting-started-with-zasm) ·
[Language reference](zasm/ZASM-Reference.md) ·
[Mnemonic support](zasm/ZASM-Mnemonics.md) ·
[Examples](zasm/ZASM-Examples.md) ·
[Debugger](debugger/index.md) ·
[Source code](https://github.com/SuessLabs/ZeroCompiler)

## Documentation Library

Start with the chapter-based [Zero Assembly Programmers Guide](zasm/index.md).
It includes a first program, fundamentals, functions, a complete Notepad project,
compiler/debugger usage, architecture, and mnemonic/ASCII appendices.

| Book | Status |
| --- | --- |
| [Zero Assembly Programmers Guide](zasm/index.md) | Main learning guide |
| [Zero and Zero.CLI Guide](zero/index.md) | Companion book placeholder |
| [Zero IDE User Guide](https://suesslabs.github.io/Zero.Ide/ide/) | Installation, first project, and debugging |
| [Zero.DBG User Guide](dbg/index.md) | Companion book placeholder; existing debugger docs retained |

## About

The Zero programming language and compiler project (_AKA: Null Compiler_). **Zero** is a simple, fast, and efficient programming language for the x86-64 architecture.

The compiler generates Windows x86 PE32 console executables (including programs
that create Windows GUI controls) and static Linux x86-64 ELF64 executables using
syscalls. Shared-library ELF linking, DLL output, additional architectures, macOS,
and STM32 remain future work. See [Linux x86-64 support](linux64.md).

## Zero Language Suite

* **Zero** - _Zero Assembly and command line compiler tooling (Zero.Cli)_
* **Zero.Ide** - _Integrated development environment with [its own documentation](https://suesslabs.github.io/Zero.Ide/)_
* **Zero.Dbg** - _Debugger_


### File Types

| Ext | File Type |
|-|-|
| `.zasm` | Zero assembly source file |
| `.zh`   | Zero (_assembly_) header file |
| `.zsrc` | Zero language source file (_coming soon_) |
| `.zero`, `.zproj` | Zero project/workspace file (_coming soon_) |

## What Zero Supports Today

| Feature | Current support |
| --- | --- |
| Assembly input | `.zasm` source files using Intel-style operand order. |
| Executable output | Windows x86 PE32 and static Linux x86-64 ELF64 executables. |
| Target selection | `#TARGET linux-x64` or `--target linux-x64`; existing source defaults to `windows-x86`. |
| Compiler command | `zero.exe` on Windows; `zero` on Linux/macOS. |
| Compile and run | `run` builds a source file, executes it, and returns its exit code. |
| Native distribution | Self-contained Native AOT compiler; no .NET runtime needed to run it. |
| Instructions | Data movement, integer addition/subtraction, bitwise operations, comparisons, branches, calls, and returns. |
| Data | `DB`, `DW`, and `DD`; Linux x64 also supports numeric `DQ`. Named UTF-8 strings use `DB`. |
| Symbols | Labels, forward references, and named data addresses. |
| Windows libraries | `#IMPORT` declares DLL functions; call them with `call [FunctionName]`. |
| Shared headers | `using "file.zh"`, nested includes, include-once behavior, and repeatable `-I` paths. |
| Diagnostics | Source filename and line number, including errors inside headers. |
| Debugger | Windows x86 source breakpoints, F5 continue, F10 Step Over, Play/Pause and a docked register viewer on Windows x64. |
| Samples | Console output, arithmetic, string concatenation, MessageBox, and Windows controls. |

The compiler's host architecture and its output architecture are separate. The
Windows x64 release generates **Windows x86** programs by default and can also
cross-compile Linux x86-64 ELF64 output. See [Linux x86-64](linux64.md).
Windows APIs can create windows and controls, but the current output still uses
the console subsystem. Linux shared-library linking, ARM, Windows x64, macOS,
and STM32 backends remain future work.

## Download and Install

For debugger implementation details, see the [debugger guide](debugger/index.md),
[source-map architecture](debugger/architecture.md),
[Windows PE engine](debugger/winpe.md), and [debugger tests](debugger/testing.md).

1. Open the [latest release](https://github.com/SuessLabs/ZeroCompiler/releases/latest).
2. Under **Assets**, download `zero-v<version>-win-x64.zip`.
3. Extract the ZIP into a folder where you can save files.
4. Open PowerShell in that folder and run:

   ```powershell
   .\zero.exe --help
   ```

Keep this layout when moving or installing the compiler:

```text
zero.exe
include/
  windows/
    console.zh
    windows.zh
    ...
  linux/                  # Drafts for future ELF support.
    libc/
    syscalls/
samples/
  Linux/
    linux64-cli-01-hello.zasm
    ...
  Windows/
    win-cli-01-hello-using.zasm
    ...
```

Both executable names run the same compiler. There is no installer, and the native
release does not require .NET to be installed. Keep `include` beside the executables
so shared headers can be found from any working directory.

## Getting Started with ZASM

Save this as `hello-zero.zasm` in the extracted release folder. Make sure the
extension is `.zasm`, rather than `.txt`.

```asm
; Print a greeting using the shipped console header.
using "windows/console.zh"

  jmp start               ; Skip the bytes stored below.

message db 'Hello Zero!', 0

start:
  push message            ; Pass the string's address.
  call [puts]             ; Print the string and a newline.
  add esp, 4              ; Remove the one 32-bit argument.

  push 0                  ; Return exit code 0.
  call [exit]
```

Compile and run it:

```powershell
.\zero.exe run hello-zero.zasm
```

Output:

```text
Hello Zero!
```

The compiler creates `hello-zero.exe` beside the source file. Run it again with
`.\hello-zero.exe`, or omit `run` to compile without executing.

### Read the Program

| Term | Meaning | Example |
| --- | --- | --- |
| Statement | A source line that declares something or requests an operation. | `using "windows/console.zh"` |
| Mnemonic  | The short name of a CPU instruction. | `push`, `call`, `add` |
| Operand   | A value, register, address, or label used by an instruction. | `message` in `push message` |
| Register  | A small storage location inside the CPU. | `esp` is the stack pointer. |
| Assembler directive | Tells the compiler to define data or imports rather than execute an instruction. | `db`, `#IMPORT` |
| Label     | A name for a position in the program. | `start:` |
| Comment   | Explanatory text ignored by the compiler. | `; Print a greeting` |

`using` inserts the header's source. `windows/console.zh` declares the DLL imports for
`puts`, `printf`, and `exit`. `jmp start` skips the inline string data. `puts`
prints a zero-terminated string and adds a newline. Its cdecl calling convention
requires the caller to remove the argument with `add esp, 4`.

## Command-Line Guide

```powershell
# Compile; output defaults to hello-zero.exe.
.\zero.exe hello-zero.zasm

# Choose an output file.
.\zero.exe hello-zero.zasm greeting.exe

# Compile and execute; wait for the program's exit code.
.\zero.exe run hello-zero.zasm

# Add header search directories in order.
.\zero.exe run hello-zero.zasm -I "headers" -I "C:\Libraries\Zero"

```

Use `-h` or `--help` for help. `--include` is an alternative to `-I`.
A compilation failure prevents `run` from executing an older output file.
See the [reference for command options and error codes](zasm/ZASM-Reference.md#command-line-and-errors).

## ZASM Language at a Glance

Use one instruction or directive per line. Operands are separated by commas;
when an instruction has a destination, it comes first. Mnemonics, register names,
and labels are case-insensitive. Preserve the spelling of DLL export names.
Semicolons start comments outside quoted strings; they are not required terminators.

### Mnemonics

See the [mnemonic support inventory](zasm/ZASM-Mnemonics.md) for categories,
supported operand forms, and missing instructions across Windows PE and Linux ELF.

| Group | Supported mnemonics | Example |
| --- | --- | --- |
| Data and addresses | `MOV`, `LEA` | `mov eax, 42` |
| Stack | `PUSH`, `POP` | `push eax` |
| Arithmetic | `ADD`, `SUB` | `add eax, 5` |
| Bitwise | `AND`, `OR`, `XOR` | `xor eax, eax` |
| Comparisons | `CMP`, `TEST` | `cmp eax, 42` |
| Branches | `JMP`, `JZ`, `JNZ`, `JZ8`, `JNZ8` | `jz done` |
| Procedures | `CALL`, `RET` | `call calculate` |
| Other | `NOP`, `INT` | `nop` |

The table above summarizes Windows x86. See [Linux x64 instruction forms](linux64.md#essential-amd64-instructions)
for 64-bit registers, memory stores, indirect calls, and `SYSCALL`.
Only the operand forms listed in the [instruction reference](zasm/ZASM-Reference.md#instruction-reference)
are supported. For example, `mov eax, 42` and `mov eax, [value]` work;
register-to-register `MOV` and memory stores are Coming Soon.

### Operands and Registers

| Operand | Example | Meaning |
| --- | --- | --- |
| Decimal integer | `42` | A constant value. |
| Hexadecimal integer | `0x2A` or `2Ah` | The same value written in base 16. |
| Register | `eax` | A CPU storage location. |
| Label or symbol | `message` | An address, or a branch target where required. |
| Memory | `[value]`, `[eax]`, `[esp + 4]` | Read memory or calculate an address, depending on the instruction. |
| Quoted string | `'Hello'` | Text accepted by `DB`, rather than an instruction operand. |

The current instruction forms use the 32-bit registers **EAX, EBX, ECX, EDX,
ESI, EDI, EBP, and ESP**. Other widths and SIMD registers are future work.
See [register roles and memory addressing](zasm/ZASM-Reference.md#registers).

### Directives, Labels, and Statements

| Syntax | Purpose | Example |
| --- | --- | --- |
| `DB` | Emit bytes or UTF-8 string bytes. | `message db 'Hello', 0` |
| `DW` | Emit 16-bit integer values. | `count: dw 42` |
| `DD` | Emit 32-bit integer values. | `value: dd 42` |
| `label:` | Name the current location. | `start: mov eax, 42` |
| `using "file.zh"` | Include another source file. | `using "windows/console.zh"` |
| `#IMPORT dll, function` | Declare one or more imported functions. | `#IMPORT kernel32.dll, ExitProcess` |
| `; comment` | Add a comment or trailing explanation. | `ret ; Return to caller` |

Use a colon for labels before `DW` and `DD`; only `DB` also supports the
colon-free form shown above. Data currently lives alongside instructions in the
read-only code section. Start with a jump when inline data appears before your code.
The first emitted byte is the entry point; the name `start` has no special meaning.

Include search order is the current working directory, then each `-I` directory,
then `include` beside the compiler. Nested headers use the same search order.
See [Using included files](zasm/ZASM-Include-Files.md) for nested headers,
cycle detection, source locations, and library integration.

Read the [full ZASM reference](zasm/ZASM-Reference.md) for strings, labels, instruction
forms, imports, calling conventions, and current limitations.

## Examples and Tutorials

Start with the [complete basic examples](zasm/ZASM-Examples.md): console text, integer
addition with formatted output, and a Windows MessageBox. Each includes a command
and expected behavior.

From the release folder, also try:

```powershell
.\zero.exe run samples\Windows\win-cli-01-hello-using.zasm
.\zero.exe run samples\Windows\win-cli-02-console-printf-db-vars.zasm
.\zero.exe run samples\Windows\win-cli-02-integer-math.zasm
.\zero.exe run samples\Windows\win-cli-05-string-concat.zasm
.\zero.exe run samples\Windows\win-ui-02-controls.zasm
```

- [String concatenation tutorial](zasm/ZASM-Tutorial-Concat.md): a short walkthrough with a mnemonic table.
- [Sample guide](https://github.com/SuessLabs/ZeroCompiler/blob/master/samples/readme.md): console, arithmetic, strings, MessageBox, and controls.
- [Windows API headers](windows-headers.md): core Windows APIs, controls, dialogs, drawing, shell, networking, COM, and more.
- [Linux x86-64 and ELF64](linux64.md): compile and run a syscall-based Linux console application.
- [Linux header drafts](linux-headers.md): future glibc interfaces and architecture-specific syscall references.
- [Header catalog](https://github.com/SuessLabs/ZeroCompiler/blob/master/include/readme.md): all shipped `.zh` files and calling rules.
- [Assembly overview and opcodes](zasm/ZASM-Intro.md): a compact companion to the language reference.

## Build and Contribute

Clone the repository and run `.\build.bat` from its root. This builds the compiler,
validates every ZASM sample, and publishes `zero.exe`, `include`, and
`samples` into `publish`.

- [Building Zero](building.md): prerequisites, AOT publishing, sample validation, and version settings.
- [Automatic versioning and releases](builds-AutoVersioning.md): GitHub Actions version increments, tags, and releases.
- [Project background and original language ideas](readme.md): history and proposed higher-level syntax.
- [Future formats and architectures](designs/Future-Formats-and-Targets.md): shared parsing with separate target backends.
- [ZSRC console proof of concept](designs/ZSRC-v0.3-POC-Console.md): a future high-level language example.
- [Assembly syntax sandbox](zasm/ZASM-vNext-Sandbox.md): experimental proposals, including directives that are not implemented.

The reference describes the current compiler. Historical examples and design
proposals are labeled separately so they can evolve without implying support today.

## Coming Soon

See the [ZASM feature roadmap](zasm/ZASM-Coming-Soon.md) for implemented assembly
features, proposed key features, and nice-to-have improvements.

These are documentation placeholders and development ideas, with no promised release date.
They are not current compiler capabilities.

| Topic | Placeholder |
| --- | --- |
| Higher-level Zero / `.zsrc` | **Coming Soon:** specify grammar, types, expressions, functions, scopes, and a first working program. |
| More x86 instructions | **Coming Soon:** multiplication/division, additional conditions, and more data movement forms. |
| Additional register widths | **Coming Soon:** 8-bit, 16-bit, and SIMD forms; essential Linux x64 forms are documented today. |
| Writable data and sections | **Coming Soon:** define data sections, buffers, alignment, and memory stores. |
| Macros and constants | **Coming Soon:** define reusable constants, expressions, macros, and conditional assembly. |
| Projects and libraries | **Coming Soon:** document `.zprj`, multi-file linking, objects, and exports. |
| More targets | **Coming Soon:** Windows x64, ARM/ARM64, macOS, STM32, and dynamic ELF linking. |
| GUI output selection | **Coming Soon:** select a GUI subsystem without an accompanying console window. |
| Debugging | **Coming Soon:** debugger setup, symbols, source stepping, and troubleshooting walkthroughs. |
| More tutorials | **Coming Soon:** loops, reusable procedures, stack frames, and a step-by-step controls application. |

Contributors can replace these placeholders with tested syntax and examples as
features become available. See the [reference's limitations](zasm/ZASM-Reference.md#current-limitations)
before adapting assembly from another assembler.
