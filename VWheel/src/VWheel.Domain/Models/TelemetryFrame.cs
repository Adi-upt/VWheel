namespace VWheel.Domain.Models;

public readonly record struct TelemetryFrame(
    ushort Rpm,
    ushort MaxRpm,
    ushort UpshiftRpm,
    float SpeedKmh,
    sbyte Gear,
    byte FuelPercent,
    ushort StatusFlags,
    int LapDeltaMs = 0,
    byte TireTempFL = 0,
    byte TireTempFR = 0,
    byte TireTempRL = 0,
    byte TireTempRR = 0,
    byte TireWearFL = 0,
    byte TireWearFR = 0,
    byte TireWearRL = 0,
    byte TireWearRR = 0);
