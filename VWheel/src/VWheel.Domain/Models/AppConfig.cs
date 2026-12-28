namespace VWheel.Domain.Models;

public sealed record AppConfig(
    string Language = "en",
    uint DeviceId = 1,
    AxisCalibration? Calibration = null)
{
    public AxisCalibration EffectiveCalibration => Calibration ?? new AxisCalibration();
}
