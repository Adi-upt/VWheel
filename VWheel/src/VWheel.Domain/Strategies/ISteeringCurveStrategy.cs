using VWheel.Domain.Models;

namespace VWheel.Domain.Strategies;

public interface ISteeringCurveStrategy
{
    int MapAngleToAxis(float angleDeg, AxisCalibration calibration);
}
