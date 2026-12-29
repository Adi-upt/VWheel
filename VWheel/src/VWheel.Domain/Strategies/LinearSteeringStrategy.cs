using VWheel.Domain.Models;

namespace VWheel.Domain.Strategies;

public sealed class LinearSteeringStrategy : ISteeringCurveStrategy
{
    public const int MinAxisValue = 1;
    public const int MaxAxisValue = 32767;

    public int MapAngleToAxis(float angleDeg, AxisCalibration calibration)
    {
        if (!float.IsFinite(angleDeg))
        {
            return 16384;
        }

        float halfLock = MathF.Max(1f, calibration.MaxRotationDegrees / 2f);
        float clamped = Math.Clamp(angleDeg, -halfLock, halfLock);
        float normalized = (clamped + halfLock) / (2f * halfLock);
        int value = (int)MathF.Round(normalized * (MaxAxisValue - MinAxisValue)) + MinAxisValue;
        return Math.Clamp(value, MinAxisValue, MaxAxisValue);
    }
}
