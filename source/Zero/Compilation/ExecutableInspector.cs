// Copyright Xeno Innovations, Inc. 2026
// See the LICENSE file in the project root for more information.

using System;
using System.Buffers.Binary;
using System.IO;
using System.Reflection.PortableExecutable;

namespace Zero.Compilation;

/// <summary>Identifies the supported executable targets from their binary headers.</summary>
public static class ExecutableInspector
{
  private const byte ElfClass64 = 2;
  private const byte ElfLittleEndian = 1;
  private const ushort ElfMachineX64 = 62;
  private const uint ElfSignature = 0x464C457F;
  private const int ExecutableHeaderLength = 20;
  private const ushort PeSignature = 0x5A4D;

  /// <summary>Reads the target encoded by a supported PE or ELF executable.</summary>
  /// <param name="executablePath">The path of the executable to inspect.</param>
  /// <returns>The operating system, architecture, and executable format read from the file.</returns>
  public static CompilationTarget ReadTarget(string executablePath)
  {
    using var stream = File.OpenRead(executablePath);
    if (stream.Length < ExecutableHeaderLength)
      throw new InvalidOperationException("The build output is not a supported executable.");

    Span<byte> header = stackalloc byte[ExecutableHeaderLength];
    stream.ReadExactly(header);

    if (BinaryPrimitives.ReadUInt16LittleEndian(header) == PeSignature)
    {
      stream.Position = 0;
      using var pe = new PEReader(stream);

      if (pe.PEHeaders.CoffHeader.Machine == Machine.I386)
        return CompilationTarget.WindowsX86;
    }
    else if (BinaryPrimitives.ReadUInt32LittleEndian(header) == ElfSignature
          && header[4] == ElfClass64 && header[5] == ElfLittleEndian
          && BinaryPrimitives.ReadUInt16LittleEndian(header[18..]) == ElfMachineX64)
    {
      return CompilationTarget.LinuxX64;
    }

    throw new InvalidOperationException("The build output must be a Windows x86 PE or Linux x64 ELF executable.");
  }
}
