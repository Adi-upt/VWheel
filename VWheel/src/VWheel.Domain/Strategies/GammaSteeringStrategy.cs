using VWheel.Domain.Models;

namespace VWheel.Domain.Strategies;

public sealed class GammaSteeringStrategy : ISteeringCurveStrategy
{
    public const int MinAxisValue = 1;
    public const int MaxAxisValue = 32767;
    public const int CenterAxisValue = 16384;

    public int MapAngleToAxis(float angleDeg, AxisCalibration calibration)
    {
        if (!float.IsFinite(angleDeg))
        {
            return CenterAxisValue;
        }

        float halfLock = MathF.Max(1f, calibration.MaxRotationDegrees / 2f);
        float deadzone = Math.Clamp(calibration.DeadzoneDegrees, 0f, halfLock - 0.1f);
        float absAngle = MathF.Abs(angleDeg);

        if (absAngle <= deadzone)
        {
            return CenterAxisValue;
        }

        float clampedAbs = Math.Min(absAngle, halfLock);
        float linearNormalized = (clampedAbs - deadzone) / (halfLock - deadzone);
        float gamma = MathF.Max(0.1f, calibration.Gamma);
        float curved = MathF.Pow(linearNormalized, gamma);
        float signed = MathF.Sign(angleDeg) * curved;

        int value = (int)MathF.Round(((signed + 1f) / 2f) * (MaxAxisValue - MinAxisValue)) + MinAxisValue;
        return Math.Clamp(value, MinAxisValue, MaxAxisValue);
    }
}
