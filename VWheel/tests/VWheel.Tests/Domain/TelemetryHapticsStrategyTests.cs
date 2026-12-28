using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using VWheel.Domain.Strategies;
using Xunit;

namespace VWheel.Tests.Domain;

public class TelemetryHapticsStrategyTests
{
    [Fact]
    public void WarmupAndMenus_SuppressFalseSpikes()
    {
        var strategy = new SimRacingTelemetryHapticsStrategy();
        var frame = BaseFrame(speedKmh: 120f, kerbWheels: 2);

        // First 4 frames are warmup
        for (int i = 0; i < 4; i++)
        {
            Assert.Null(strategy.Evaluate(in frame, 1000 + i * 16));
        }

        // Next frame after warmup triggers kerb
        var kerb = strategy.Evaluate(in frame, 1100);
        Assert.NotNull(kerb);
        Assert.Equal(HapticSource.Kerb, kerb.Value.Source);

        // Entering menus resets warmup
        var menuFrame = BaseFrame(statusFlags: (ushort)TelemetryStatusFlags.InMenusOrPaused);
        Assert.Null(strategy.Evaluate(in menuFrame, 1200));

        // First 4 frames after leaving menus are suppressed again
        for (int i = 0; i < 4; i++)
        {
            Assert.Null(strategy.Evaluate(in frame, 1300 + i * 16));
        }
    }

    [Fact]
    public void KerbAndOffTrackAndBump_TriggerOnlyWhenMoving()
    {
        var strategy = new SimRacingTelemetryHapticsStrategy();
        Warmup(strategy, BaseFrame());

        // Stationary on kerb -> ignored
        var stationary = BaseFrame(speedKmh: 0f, kerbWheels: 2);
        Assert.Null(strategy.Evaluate(in stationary, 2000));

        // Moving on kerb -> Kerb
        var kerb = BaseFrame(speedKmh: 110f, kerbWheels: 2, maxSuspVel: 0.4f);
        var kerbSignal = strategy.Evaluate(in kerb, 2100);
        Assert.NotNull(kerbSignal);
        Assert.Equal(HapticSource.Kerb, kerbSignal.Value.Source);
        Assert.Equal((ushort)34, kerbSignal.Value.DurationMs);

        // Moving off-track on gravel -> Kerb (42 ms rumble)
        var offTrack = BaseFrame(speedKmh: 85f, offTrackWheels: 3);
        var offSignal = strategy.Evaluate(in offTrack, 2200);
        Assert.NotNull(offSignal);
        Assert.Equal(HapticSource.Kerb, offSignal.Value.Source);
        Assert.Equal((ushort)42, offSignal.Value.DurationMs);

        // Sharp suspension spike on tarmac -> Kerb (28 ms bump)
        var bump = BaseFrame(speedKmh: 90f, maxSuspVel: 0.9f);
        var bumpSignal = strategy.Evaluate(in bump, 2300);
        Assert.NotNull(bumpSignal);
        Assert.Equal(HapticSource.Kerb, bumpSignal.Value.Source);
        Assert.Equal((ushort)28, bumpSignal.Value.DurationMs);
    }

    [Fact]
    public void PaintedPianoRipple_TriggersKerb_WhileSymmetricBrakingDoesNot()
    {
        var strategy = new SimRacingTelemetryHapticsStrategy();
        Warmup(strategy, BaseFrame(speedKmh: 120f));

        // Symmetric moderate motion (smooth braking / weight transfer) -> no false kerb
        var braking = BaseFrame(speedKmh: 120f, maxSuspVel: 0.25f, suspAsym: 0.04f);
        Assert.Null(strategy.Evaluate(in braking, 2000));

        // Asymmetric ripple from painted piano kerb tagged as tarmac -> Kerb (30 ms)
        var piano = BaseFrame(speedKmh: 120f, maxSuspVel: 0.30f, suspAsym: 0.28f);
        var pianoSignal = strategy.Evaluate(in piano, 2100);
        Assert.NotNull(pianoSignal);
        Assert.Equal(HapticSource.Kerb, pianoSignal.Value.Source);
        Assert.Equal((ushort)30, pianoSignal.Value.DurationMs);
    }

    [Fact]
    public void Impact_TriggersOnJerkOrDamageDrop_HasPriority_AndIgnoresRepair()
    {
        var strategy = new SimRacingTelemetryHapticsStrategy();
        Warmup(strategy, BaseFrame(speedKmh: 140f, damage: 4.0f));

        // Wall crash with simultaneous kerb -> Impact wins
        var crash = BaseFrame(speedKmh: 120f, kerbWheels: 2, latG: 4.5f, damage: 3.85f);
        var crashSignal = strategy.Evaluate(in crash, 3000);
        Assert.NotNull(crashSignal);
        Assert.Equal(HapticSource.Impact, crashSignal.Value.Source);
        Assert.InRange(crashSignal.Value.Intensity, (byte)175, (byte)255);

        // Pit repair recovers damage (+0.5f) -> must NOT emit crash
        var repair = BaseFrame(speedKmh: 0f, damage: 4.0f);
        Assert.Null(strategy.Evaluate(in repair, 3500));

        // Pure G-force spike without damage -> Impact
        var jerk = BaseFrame(speedKmh: 120f, lonG: -4.0f, damage: 4.0f);
        var jerkSignal = strategy.Evaluate(in jerk, 3700);
        Assert.NotNull(jerkSignal);
        Assert.Equal(HapticSource.Impact, jerkSignal.Value.Source);
    }

    [Fact]
    public void GearShift_Abs_Tc_AndRevLimiter_EmitDistinctSources()
    {
        var strategy = new SimRacingTelemetryHapticsStrategy();
        Warmup(strategy, BaseFrame(rpm: 6500, maxRpm: 8000, speedKmh: 120f, gear: 3));

        // Gear upshift 3 -> 4
        var shiftUp = BaseFrame(rpm: 5200, maxRpm: 8000, speedKmh: 122f, gear: 4);
        var shiftSignal = strategy.Evaluate(in shiftUp, 4000);
        Assert.NotNull(shiftSignal);
        Assert.Equal(HapticSource.GearShift, shiftSignal.Value.Source);
        Assert.Equal((byte)165, shiftSignal.Value.Intensity);

        // ABS active
        var abs = BaseFrame(rpm: 5000, maxRpm: 8000, speedKmh: 100f, gear: 4, statusFlags: (ushort)TelemetryStatusFlags.AbsActive);
        var absSignal = strategy.Evaluate(in abs, 4200);
        Assert.NotNull(absSignal);
        Assert.Equal(HapticSource.Abs, absSignal.Value.Source);

        // TC active
        var tc = BaseFrame(rpm: 5500, maxRpm: 8000, speedKmh: 90f, gear: 4, statusFlags: (ushort)TelemetryStatusFlags.TcActive);
        var tcSignal = strategy.Evaluate(in tc, 4400);
        Assert.NotNull(tcSignal);
        Assert.Equal(HapticSource.TractionControl, tcSignal.Value.Source);

        // Rev limiter
        var limiter = BaseFrame(rpm: 7950, maxRpm: 8000, speedKmh: 160f, gear: 4);
        var limSignal = strategy.Evaluate(in limiter, 4600);
        Assert.NotNull(limSignal);
        Assert.Equal(HapticSource.RevLimiter, limSignal.Value.Source);
    }

    private static void Warmup(SimRacingTelemetryHapticsStrategy strategy, TelemetryFrame frame)
    {
        for (int i = 0; i < 4; i++)
        {
            strategy.Evaluate(in frame, 100 + i * 16);
        }
    }

    private static TelemetryFrame BaseFrame(
        ushort rpm = 5000,
        ushort maxRpm = 8000,
        float speedKmh = 100f,
        sbyte gear = 3,
        ushort statusFlags = 0,
        byte kerbWheels = 0,
        byte offTrackWheels = 0,
        float maxSuspVel = 0f,
        float latG = 0f,
        float lonG = 0f,
        float vertG = 0f,
        float damage = -1f,
        float suspAsym = 0f)
    {
        return new TelemetryFrame(
            Rpm: rpm,
            MaxRpm: maxRpm,
            UpshiftRpm: (ushort)(maxRpm * 0.95f),
            SpeedKmh: speedKmh,
            Gear: gear,
            FuelPercent: 50,
            StatusFlags: statusFlags,
            KerbWheelCount: kerbWheels,
            OffTrackWheelCount: offTrackWheels,
            MaxSuspensionVelocity: maxSuspVel,
            LateralG: latG,
            LongitudinalG: lonG,
            VerticalG: vertG,
            CarDamageTotal: damage,
            SuspensionAsymmetry: suspAsym);
    }
}
