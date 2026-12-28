namespace VWheel.Domain.Models;

public sealed record AxisCalibration(
    float MaxRotationDegrees = 360f,
    float DeadzoneDegrees = 0f,
    float Gamma = 1.0f);
