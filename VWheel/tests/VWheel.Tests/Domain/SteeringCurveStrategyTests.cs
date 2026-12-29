using VWheel.Domain.Models;
using VWheel.Domain.Strategies;
using Xunit;

namespace VWheel.Tests.Domain;

public class SteeringCurveStrategyTests
{
    [Fact]
    public void LinearSteering_CenterAngle_ReturnsMidpoint()
    {
        var strategy = new LinearSteeringStrategy();
        var calibration = new AxisCalibration(MaxRotationDegrees: 360f);

        int value = strategy.MapAngleToAxis(0f, calibration);

        Assert.Equal(16384, value);
    }

    [Fact]
    public void LinearSteering_ClampsBeyondMaxLock()
    {
        var strategy = new LinearSteeringStrategy();
        var calibration = new AxisCalibration(MaxRotationDegrees: 360f);

        Assert.Equal(1, strategy.MapAngleToAxis(-270f, calibration));
        Assert.Equal(32767, strategy.MapAngleToAxis(270f, calibration));
    }

    [Fact]
    public void GammaSteering_RespectsDeadzone()
    {
        var strategy = new GammaSteeringStrategy();
        var calibration = new AxisCalibration(MaxRotationDegrees: 360f, DeadzoneDegrees: 5f, Gamma: 2.0f);

        Assert.Equal(16384, strategy.MapAngleToAxis(0f, calibration));
        Assert.Equal(16384, strategy.MapAngleToAxis(4.5f, calibration));
        Assert.Equal(16384, strategy.MapAngleToAxis(-4.5f, calibration));
    }

    [Fact]
    public void GammaSteering_AppliesNonLinearCurveSymmetrically()
    {
        var strategy = new GammaSteeringStrategy();
        var calibration = new AxisCalibration(MaxRotationDegrees: 360f, DeadzoneDegrees: 0f, Gamma: 2.0f);

        int positiveHalf = strategy.MapAngleToAxis(90f, calibration);
        int negativeHalf = strategy.MapAngleToAxis(-90f, calibration);

        // At 0.5 input with gamma 2.0, output is 0.25 -> less sensitive near center.
        Assert.True(positiveHalf > 16384 && positiveHalf < 24576);
        Assert.True(negativeHalf < 16384 && negativeHalf > 8192);
        Assert.Equal(32768, positiveHalf + negativeHalf);
    }

    [Theory]
    [InlineData(float.NaN)]
    [InlineData(float.PositiveInfinity)]
    [InlineData(float.NegativeInfinity)]
    public void Strategies_NonFiniteAngle_ReturnCenter(float badAngle)
    {
        var calibration = new AxisCalibration(MaxRotationDegrees: 360f, DeadzoneDegrees: 2f, Gamma: 2.0f);

        Assert.Equal(16384, new LinearSteeringStrategy().MapAngleToAxis(badAngle, calibration));
        Assert.Equal(16384, new GammaSteeringStrategy().MapAngleToAxis(badAngle, calibration));
    }
}
