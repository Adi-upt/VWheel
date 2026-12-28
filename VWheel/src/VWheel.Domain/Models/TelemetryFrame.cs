namespace VWheel.Domain.Models;

public readonly record struct TelemetryFrame(
    ushort Rpm,
    ushort MaxRpm,
    ushort UpshiftRpm,
    float SpeedKmh,
    sbyte Gear,
    byte FuelPercent,
    ushort StatusFlags);
