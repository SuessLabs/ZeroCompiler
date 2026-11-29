// Copyright Xeno Innovations, Inc. 2026
// See the LICENSE file in the project root for more information.

namespace Zero.Dbg;

/// <summary>Defines shared debugger pause descriptions consumed by IDE event subscribers.</summary>
public static class DebugStopReasons
{
  /// <summary>The pause reason reported when execution hits a breakpoint after program entry.</summary>
  public const string Breakpoint = "Breakpoint";

  /// <summary>The pause reason reported after a single instruction or a temporary step-over return breakpoint completes.</summary>
  public const string StepComplete = "Step complete";
}
