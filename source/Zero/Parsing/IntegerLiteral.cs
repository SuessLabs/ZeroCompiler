// Copyright Xeno Innovations, Inc. 2026
// See the LICENSE file in the project root for more information.

using System;
using System.Globalization;
using Zero.Exceptions;

namespace Zero.Parsing;

internal static class IntegerLiteral
{
  public static ulong Parse(string text, int line)
  {
    text = text.Trim();
    try
    {
      int radix = 10;
      int start = text.StartsWith('-') || text.StartsWith('+') ? 1 : 0;
      int end = text.Length;
      if (text.StartsWith("0x", StringComparison.OrdinalIgnoreCase))
      {
        radix = 16;
        start = 2;
      }
      else if (text.EndsWith('h') || text.EndsWith('H'))
      {
        // Preserve suffix-style hexadecimal values such as 0BEEFh.
        radix = 16;
        start = 0;
        end--;
      }
      else if (text.StartsWith("0b", StringComparison.OrdinalIgnoreCase))
      {
        radix = 2;
        start = 2;
      }

      for (int i = start; i < end; i++)
      {
        if (text[i] == '_' &&
            (i == start || i + 1 == end || !IsDigit(text[i - 1], radix) || !IsDigit(text[i + 1], radix)))
          throw new FormatException();
      }

      string digits = text[start..end].Replace("_", string.Empty, StringComparison.Ordinal);
      if (radix == 16)
        return ulong.Parse(digits, NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture);
      if (radix == 2)
        return ulong.Parse(digits, NumberStyles.AllowBinarySpecifier, CultureInfo.InvariantCulture);
      string number = text.Replace("_", string.Empty, StringComparison.Ordinal);
      return number.StartsWith('-')
        ? unchecked((ulong)long.Parse(number, CultureInfo.InvariantCulture))
        : ulong.Parse(number, CultureInfo.InvariantCulture);
    }
    catch (Exception ex) when (ex is FormatException or OverflowException or ArgumentOutOfRangeException)
    {
      throw new AssemblerException(line, $"Invalid integer '{text}'");
    }
  }

  private static bool IsDigit(char value, int radix) => radix switch
  {
    2 => value is '0' or '1',
    16 => value is >= '0' and <= '9' or >= 'a' and <= 'f' or >= 'A' and <= 'F',
    _ => value is >= '0' and <= '9',
  };
}
