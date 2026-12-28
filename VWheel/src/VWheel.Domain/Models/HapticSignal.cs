using VWheel.Domain.Enums;

namespace VWheel.Domain.Models;

public readonly record struct HapticSignal(
    HapticSource Source,
    byte Intensity,
    ushort DurationMs = 0);
