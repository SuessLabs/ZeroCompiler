// Copyright Xeno Innovations, Inc. 2026
// See the LICENSE file in the project root for more information.

using Zero.Assembly;
using Zero.Compilation;
using Zero.Exceptions;

namespace Zero.Tests.ZAsmTests;

[TestClass]
public sealed class NumericLiteralTests
{
  [TestMethod]
  [DataRow("0x")]
  [DataRow("0b")]
  [DataRow("0x_DEAD")]
  [DataRow("0b_1111")]
  [DataRow("0xDEAD_")]
  [DataRow("0b1111_")]
  [DataRow("0xDEAD__BEEF")]
  [DataRow("0b11__11")]
  [DataRow("0b102")]
  [DataRow("0xG0")]
  [DataRow("12__34")]
  [DataRow("_123")]
  [DataRow("123_")]
  [DataRow("0b11111111111111111111111111111111111111111111111111111111111111111")]
  [DataRow("0x1_0000_0000_0000_0000")]
  public void InvalidIntegersProduceDiagnosticsOnBothTargets(string literal)
  {
    foreach (var target in new[] { CompilationTarget.WindowsX86, CompilationTarget.LinuxX64 })
    {
      foreach (var source in new[] { $"mov eax, {literal}", $"dd {literal}" })
        Assert.ThrowsExactly<AssemblerException>(() => new Assembler(target).Assemble([source]));
    }
  }

  [TestMethod]
  [DataRow("0x1_0000_0000")]
  [DataRow("0b1_00000000_00000000_00000000_00000000")]
  public void OversizedImmediatesAreRejectedFor32BitRegisters(string literal)
  {
    foreach (var target in new[] { CompilationTarget.WindowsX86, CompilationTarget.LinuxX64 })
      Assert.ThrowsExactly<AssemblerException>(() => new Assembler(target).Assemble([$"mov eax, {literal}"]));
  }

  [TestMethod]
  public void UnderscoresInSymbolsAndStringsKeepTheirMeaning()
  {
    foreach (var target in new[] { CompilationTarget.WindowsX86, CompilationTarget.LinuxX64 })
    {
      var bytes = new Assembler(target).Assemble([
        "mov eax, data_value", "mov eax, DEAD_BEEFh", "ret",
        "data_value: db '0b0000_1111', 0", "DEAD_BEEFh: dd 0xDEAD_BEEF"]);
      Assert.IsNotNull(bytes);
    }
  }
}
